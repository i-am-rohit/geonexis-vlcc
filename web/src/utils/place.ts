/** Format work location + state for display. */
export function formatWorkPlace(
  workLocation?: string | null,
  state?: string | null,
): string {
  const parts = [workLocation, state].filter(Boolean);
  return parts.length > 0 ? parts.join(", ") : "—";
}
