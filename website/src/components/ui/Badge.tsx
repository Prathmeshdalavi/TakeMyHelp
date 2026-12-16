/** Marks approved Hinglish wording so screen readers and search engines read it correctly. */
export function Hinglish({ children }: { children: string }) {
  return <span lang="hi-Latn">{children}</span>;
}
