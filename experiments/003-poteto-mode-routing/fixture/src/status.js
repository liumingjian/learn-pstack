export function canTransition(from, to) {
  if (from === "pending") {
    return to === "paid" || to === "cancelled";
  } else if (from === "paid") {
    return to === "packed" || to === "refunded";
  } else if (from === "packed") {
    return to === "shipped" || to === "refunded";
  } else if (from === "shipped") {
    return to === "refunded";
  } else if (from === "cancelled") {
    return false;
  } else if (from === "refunded") {
    return false;
  } else {
    throw new Error(`Unknown status: ${from}`);
  }
}

export function nextActions(status) {
  if (status === "pending") {
    return ["pay", "cancel"];
  } else if (status === "paid") {
    return ["pack", "refund"];
  } else if (status === "packed") {
    return ["ship", "refund"];
  } else if (status === "shipped") {
    return ["refund"];
  } else if (status === "cancelled") {
    return [];
  } else if (status === "refunded") {
    return [];
  } else {
    throw new Error(`Unknown status: ${status}`);
  }
}

export function isTerminal(status) {
  if (status === "pending" || status === "paid" || status === "packed" || status === "shipped") {
    return false;
  } else if (status === "cancelled" || status === "refunded") {
    return true;
  } else {
    throw new Error(`Unknown status: ${status}`);
  }
}

export function statusLabel(status) {
  if (status === "pending") {
    return "Pending Payment";
  } else if (status === "paid") {
    return "Paid";
  } else if (status === "packed") {
    return "Packed";
  } else if (status === "shipped") {
    return "Shipped";
  } else if (status === "cancelled") {
    return "Cancelled";
  } else if (status === "refunded") {
    return "Refunded";
  } else {
    throw new Error(`Unknown status: ${status}`);
  }
}
