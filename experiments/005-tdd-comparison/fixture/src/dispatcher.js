export function createDispatcher({
  transport,
  clock = () => Date.now(),
  maxRetries = 2,
}) {
  if (!transport || typeof transport.deliver !== "function") {
    throw new TypeError("transport.deliver must be a function");
  }

  const deliveredIds = new Set();
  const history = [];

  async function send(event) {
    if (!event || typeof event.id !== "string" || event.id.trim() === "") {
      throw new TypeError("event.id must be a non-empty string");
    }

    if (deliveredIds.has(event.id)) {
      return { status: "duplicate", attempts: 0, id: event.id };
    }

    let lastError = null;
    for (let attempt = 1; attempt <= maxRetries + 1; attempt += 1) {
      try {
        history.push({
          id: event.id,
          recipient: event.recipient,
          message: event.message,
          deliveredAt: clock(),
        });
        await transport.deliver(event);
        deliveredIds.add(event.id);
        return { status: "delivered", attempts: attempt, id: event.id };
      } catch (error) {
        lastError = error;
      }
    }

    return {
      status: "failed",
      attempts: maxRetries + 1,
      id: event.id,
      error: lastError,
    };
  }

  function getHistory() {
    return history.map((entry) => ({ ...entry }));
  }

  return { send, getHistory };
}
