import { calculateTotal } from "./pricing.mjs";

export function formatReceipt(items) {
  const total = calculateTotal(items);
  return `Total: $${total.toFixed(2)}`;
}
