import { formatReceipt } from "./receipt.mjs";

export function checkout(items) {
  return {
    summary: formatReceipt(items),
    count: items.length,
  };
}
