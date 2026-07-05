const GEMINI_KEY = import.meta.env.VITE_GEMINI_API_KEY as string | undefined;

export const aiEnabled = Boolean(GEMINI_KEY);

export interface AiSuggestion {
  category_slug: string;
  severity: number;
  improved_title: string;
}

export async function suggestIssueDetails(
  title: string,
  description: string,
  categorySlugs: string[],
): Promise<AiSuggestion | null> {
  if (!GEMINI_KEY) return null;

  const prompt = `You are a civic-issue triage assistant for an Indian municipality.
Given a citizen's issue report, respond with ONLY a JSON object (no markdown) with keys:
- "category_slug": best match from this list: ${categorySlugs.join(", ")}
- "severity": integer 1-5 (1=cosmetic, 3=inconvenient, 5=dangerous/urgent)
- "improved_title": a clear, concise title (max 80 chars)

Report title: ${title}
Report description: ${description || "(none)"}`;

  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${GEMINI_KEY}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: { temperature: 0.2, responseMimeType: "application/json" },
      }),
    },
  );
  if (!res.ok) return null;

  const data = await res.json();
  const text: string | undefined = data?.candidates?.[0]?.content?.parts?.[0]?.text;
  if (!text) return null;

  try {
    const parsed = JSON.parse(text) as AiSuggestion;
    if (!categorySlugs.includes(parsed.category_slug)) return null;
    parsed.severity = Math.min(5, Math.max(1, Math.round(parsed.severity)));
    return parsed;
  } catch {
    return null;
  }
}
