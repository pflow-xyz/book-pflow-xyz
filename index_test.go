package book

import (
	"os"
	"regexp"
	"strings"
	"testing"
)

// A chapter's Learning objective is the one source for how the chapter is
// described: seo-postprocess.py turns it into the page description, and
// genindex.py copies it into outline.md and llms.txt. This test holds the
// copies to the source, so an edit to an objective that nobody carried over
// fails the build instead of leaving the indexes to drift. The fix is
// `python3 genindex.py`.
var (
	objectiveLine = regexp.MustCompile(`(?m)^\*\*Learning objective\*\*:\s*(.+)$`)
	mdMarks       = regexp.MustCompile("[`*]")
	mdLinkText    = regexp.MustCompile(`!?\[([^\]]*)\]\([^)]*\)`)
	spaces        = regexp.MustCompile(`\s+`)
)

// plain is genindex.py's normalisation: drop emphasis and code marks, keep a
// link's text, collapse whitespace.
func plain(s string) string {
	s = mdMarks.ReplaceAllString(s, "")
	s = mdLinkText.ReplaceAllString(s, "$1")
	return strings.TrimSpace(spaces.ReplaceAllString(s, " "))
}

func TestIndexesCarryObjectives(t *testing.T) {
	read := func(name string) string {
		b, err := os.ReadFile(name)
		if err != nil {
			t.Fatal(err)
		}
		return spaces.ReplaceAllString(string(b), " ") // llms.txt wraps its lines
	}
	outline, llms := read("outline.md"), read("llms.txt")

	summary, err := os.ReadFile("chapters/SUMMARY.md")
	if err != nil {
		t.Fatal(err)
	}
	entry := regexp.MustCompile(`\(([^)]+\.md)\)`)
	n := 0
	for _, m := range entry.FindAllStringSubmatch(string(summary), -1) {
		b, err := os.ReadFile("chapters/" + m[1])
		if err != nil {
			t.Fatal(err)
		}
		o := objectiveLine.FindStringSubmatch(string(b))
		if o == nil {
			continue // the preface and the appendices have no objective line
		}
		n++
		want := plain(o[1])
		if !strings.Contains(outline, want) {
			t.Errorf("outline.md does not carry the objective of %s: %q (run python3 genindex.py)", m[1], want)
		}
		if !strings.Contains(llms, want) {
			t.Errorf("llms.txt does not carry the objective of %s: %q (run python3 genindex.py)", m[1], want)
		}
	}
	if n < 20 {
		t.Errorf("found only %d chapter objectives; the test is not looking at the chapters", n)
	}
}
