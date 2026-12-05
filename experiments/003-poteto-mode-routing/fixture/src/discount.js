const PROMO_RATES = {
  SAVE10: 0.1,
  SAVE20: 0.2,
};

export function applyPromoDiscount(order) {
  const rate = order.promoCode ? (PROMO_RATES[order.promoCode] ?? 0) : 0;
  const discountCents = Math.round(order.subtotalCents * rate);
  order.discountCents = discountCents;
  order.subtotalCents -= discountCents;
  return order.subtotalCents;
}
