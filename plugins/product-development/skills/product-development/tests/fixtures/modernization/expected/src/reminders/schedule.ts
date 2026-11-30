// Synthetic shipped code for the modernization fixture: what the
// event-reminders feature does in production.

export type Response = "accepted" | "tentative" | "declined";

export const REMINDER_LEAD_MINUTES = 10;

export const CHANNELS = ["push"] as const;

export function reminderTime(start: Date): Date {
  return new Date(start.getTime() - REMINDER_LEAD_MINUTES * 60_000);
}

export function shouldRemind(response: Response): boolean {
  return response !== "declined";
}
