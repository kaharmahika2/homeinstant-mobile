/**
 * HomeInstant — Firebase Cloud Functions (authoritative RBAC enforcement).
 *
 * Deploy:
 *   cd functions && npm install
 *   firebase deploy --only functions
 *
 * These callable functions are the trusted backend for sensitive actions.
 * The Flutter client mirrors the same rules, but THESE are authoritative.
 */
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

initializeApp();
const db = getFirestore();
const auth = getAuth();

const ORDER_FLOW = [
  'placed',
  'confirmed',
  'packing',
  'ready_for_pickup',
  'on_the_way',
  'delivered',
];

/** Reads the caller's role from their users/{uid} doc (Firestore is the
 *  source of truth synced with Custom Claims). */
async function callerRole(uid) {
  const doc = await db.collection('users').doc(uid).get();
  const role = doc.exists ? doc.data().role : 'customer';
  return role === 'user' ? 'customer' : role;
}

async function requireAuth(request) {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required');
  return request.auth.uid;
}

/** Admin assigns/changes a user's role. Sets BOTH the Firestore profile
 *  and the Firebase Custom Claim, then forces a token refresh client-side. */
exports.assignRole = onCall(async (request) => {
  const uid = await requireAuth(request);
  const { targetUid, role } = request.data || {};
  const validRoles = ['customer', 'admin', 'store_manager', 'delivery_partner'];
  if (!targetUid || !validRoles.includes(role)) {
    throw new HttpsError('invalid-argument', 'Invalid target or role');
  }
  if ((await callerRole(uid)) !== 'admin') {
    throw new HttpsError('permission-denied', 'Only admins can assign roles');
  }
  if (targetUid === uid && role !== 'admin') {
    // Admins may demote themselves only via another admin — block self-change.
    throw new HttpsError('permission-denied', 'Cannot change your own role');
  }
  await db.collection('users').doc(targetUid).update({ role });
  await auth.setCustomUserClaims(targetUid, { role });
  await db.collection('auditLogs').add({
    action: 'role_change',
    actorUid: uid,
    details: { targetUid, role },
    createdAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
});

/** Validates an order status transition server-side.
 *  data: { orderId, status }
 *  Role rules mirror the Firestore rules + client guards. */
exports.transitionOrderStatus = onCall(async (request) => {
  const uid = await requireAuth(request);
  const { orderId, status } = request.data || {};
  if (!orderId || !status) {
    throw new HttpsError('invalid-argument', 'orderId and status required');
  }
  const ref = db.collection('orders').doc(orderId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError('not-found', 'Order not found');
  const order = snap.data();
  const current = order.status;
  const role = await callerRole(uid);
  const isOwner = order.userId === uid || order.customerId === uid;

  const allowed =
    role === 'admin' ||
    (role === 'store_manager' &&
      ((current === 'placed' && status === 'confirmed') ||
        (current === 'confirmed' && status === 'packing') ||
        (current === 'packing' && status === 'ready_for_pickup') ||
        (current === 'ready_for_pickup' && status === 'on_the_way' &&
          order.deliveryPartnerId))) ||
    (role === 'delivery_partner' &&
      order.deliveryPartnerId === uid &&
      current === 'on_the_way' &&
      status === 'delivered') ||
    (role === 'customer' && isOwner && status === 'cancelled');

  if (!allowed) {
    throw new HttpsError(
      'permission-denied',
      `Role "${role}" cannot move order ${current} → ${status}`,
    );
  }
  const update = {
    status,
    updatedAt: FieldValue.serverTimestamp(),
    statusHistory: FieldValue.arrayUnion([
      { status, byUid: uid, byRole: role, at: new Date().toISOString() },
    ]),
  };
  if (role === 'store_manager' && !order.storeManagerId) {
    update.storeManagerId = uid;
  }
  if (status === 'delivered') update.paymentStatus = 'paid';
  await ref.update(update);
  await db.collection('auditLogs').add({
    action: 'order_status_change',
    actorUid: uid,
    details: { orderId, from: current, to: status },
    createdAt: FieldValue.serverTimestamp(),
  });
  return { ok: true, status };
});

/** Assigns a delivery partner to an order (admin or store manager). */
exports.assignDeliveryPartner = onCall(async (request) => {
  const uid = await requireAuth(request);
  const { orderId, partnerUid, partnerName } = request.data || {};
  if (!orderId || !partnerUid) {
    throw new HttpsError('invalid-argument', 'orderId and partnerUid required');
  }
  const role = await callerRole(uid);
  const partnerRole = await callerRole(partnerUid);
  if (partnerRole !== 'delivery_partner') {
    throw new HttpsError('invalid-argument', 'Target is not a delivery partner');
  }
  const ref = db.collection('orders').doc(orderId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError('not-found', 'Order not found');
  const status = snap.data().status;
  const canAssign =
    role === 'admin' ||
    (role === 'store_manager' &&
      ['packing', 'ready_for_pickup'].includes(status));
  if (!canAssign) {
    throw new HttpsError('permission-denied', 'Cannot assign a partner now');
  }
  await ref.update({
    deliveryPartnerId: partnerUid,
    deliveryPartnerName: partnerName || '',
    updatedAt: FieldValue.serverTimestamp(),
  });
  await db.collection('auditLogs').add({
    action: 'partner_assigned',
    actorUid: uid,
    details: { orderId, partnerUid },
    createdAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
});

/** Delivery partner marks their assigned on_the_way order delivered. */
exports.markDelivered = onCall(async (request) => {
  const uid = await requireAuth(request);
  const { orderId } = request.data || {};
  if (!orderId) throw new HttpsError('invalid-argument', 'orderId required');
  const ref = db.collection('orders').doc(orderId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError('not-found', 'Order not found');
  const order = snap.data();
  if ((await callerRole(uid)) !== 'delivery_partner' ||
      order.deliveryPartnerId !== uid ||
      order.status !== 'on_the_way') {
    throw new HttpsError(
      'permission-denied',
      'Only the assigned partner can deliver an on_the_way order',
    );
  }
  await ref.update({
    status: 'delivered',
    paymentStatus: 'paid',
    updatedAt: FieldValue.serverTimestamp(),
    statusHistory: FieldValue.arrayUnion([
      {
        status: 'delivered',
        byUid: uid,
        byRole: 'delivery_partner',
        at: new Date().toISOString(),
      },
    ]),
  });
  await db.collection('auditLogs').add({
    action: 'order_status_change',
    actorUid: uid,
    details: { orderId, from: 'on_the_way', to: 'delivered' },
    createdAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
});
