/** Formats an ISO 8601 UTC time as `YYYY-MM-DD HH:MM UTC` for display. */
export function formatBuiltAt(iso: string): string {
  return `${iso.slice(0, 10)} ${iso.slice(11, 16)} UTC`;
}
