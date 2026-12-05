import { applyPromoDiscount } from "./discount.js";
import { canTransition, isTerminal } from "./status.js";

export function createOrder({ id, items, promoCode = null, taxRate = 0.08 }) {
  const subtotalCents = items.reduce((sum, item) => sum + item.priceCents * item.qty, 0);
  const order = {
    id,
    items,
    promoCode,
    taxRate,
    status: "pending",
    subtotalCents,
    discountCents: 0,
    taxCents: 0,
    totalCents: subtotalCents,
  };
  return recalculateOrder(order);
}

export function recalculateOrder(order) {
  const discountedSubtotal = applyPromoDiscount(order);
  order.taxCents = Math.round(discountedSubtotal * order.taxRate);
  order.totalCents = discountedSubtotal + order.taxCents;
  return order;
}

export function transitionOrder(order, nextStatus) {
  if (!canTransition(order.status, nextStatus)) {
    throw new Error(`Cannot transition from ${order.status} to ${nextStatus}`);
  }
  order.status = nextStatus;
  return order;
}

export function isOrderClosed(order) {
  return isTerminal(order.status);
}
