export function translationQuote(days) {
  const count = Number(days);
  if (!Number.isInteger(count) || count < 1 || count > 1000) return null;
  // 0.000001 Pi/day, represented as millionths of Pi to avoid float drift.
  return Object.freeze({
    days: count,
    dailyPricePi: "0.000001",
    totalPricePi: (count / 1000000).toFixed(6),
    separateFromPremium: true,
    paymentExecutionEnabled: false,
    entitlementGrantEnabled: false
  });
}

export function translatedMessage(original, translated, targetLocale, consent) {
  if (consent !== true || typeof original !== "string" || typeof translated !== "string" || !targetLocale) return null;
  return Object.freeze({
    original,
    translated,
    targetLocale: String(targetLocale).slice(0, 20),
    originalPreserved: true,
    userConsented: true
  });
}

export function equalSharePreview(totalMinorUnits, memberCount) {
  const total = BigInt(totalMinorUnits);
  const members = Number(memberCount);
  if (total < 0n || !Number.isInteger(members) || members < 1 || members > 500) return null;
  return Object.freeze({
    memberCount: members,
    shareMinorUnits: (total / BigInt(members)).toString(),
    remainderMinorUnits: (total % BigInt(members)).toString(),
    payoutExecutionEnabled: false
  });
}

export const COMMUNITY_POLICY = Object.freeze({
  publicChatEnabled: false,
  autoTranslationEnabled: false,
  translationPaymentsEnabled: false,
  teamRevenuePayoutsEnabled: false,
  publicLeaderboardEnabled: false
});
