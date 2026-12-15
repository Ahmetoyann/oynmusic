const ACTIVE_STATES = new Set([
  'SUBSCRIPTION_STATE_ACTIVE',
  'SUBSCRIPTION_STATE_CANCELED',
  'SUBSCRIPTION_STATE_IN_GRACE_PERIOD',
]);

export function evaluatePlaySubscription(
  subscription,
  expectedProductId,
  nowMillis = Date.now(),
) {
  const state =
    subscription?.subscriptionState ?? 'SUBSCRIPTION_STATE_UNSPECIFIED';
  const lineItem = subscription?.lineItems?.find(
    (item) => item.productId === expectedProductId,
  );
  const expiryMillis = Date.parse(lineItem?.expiryTime ?? '');
  const active =
    Boolean(lineItem) &&
    ACTIVE_STATES.has(state) &&
    Number.isFinite(expiryMillis) &&
    expiryMillis > nowMillis;

  return {
    active,
    expiresAt: active ? new Date(expiryMillis).toISOString() : null,
    subscriptionState: state,
  };
}
