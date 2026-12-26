package book

import (
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
)

// The Try it links (chapters, glossary, llms.txt) are written from the
// ontology's triples by trylinks.py and genindex.py. This test fails when a
// link was edited by hand, when the copy of the triples is not the one the lock
// names, or when a generator was not run after a sync.
func runPy(t *testing.T, dir string, args ...string) (string, error) {
	t.Helper()
	cmd := exec.Command("python3", args...)
	cmd.Dir = dir
	b, err := cmd.CombinedOutput()
	return string(b), err
}

func TestTryItLinksAreCurrent(t *testing.T) {
	if _, err := exec.LookPath("python3"); err != nil {
		t.Skip("python3 not installed")
	}
	for _, script := range []string{"trylinks.py", "genindex.py"} {
		if out, err := runPy(t, ".", script, "--check"); err != nil {
			t.Errorf("%s --check: %v\n%s", script, err, out)
		}
	}
	// The check sees each way the links can go wrong, on a copy of the book.
	link := regexp.MustCompile(`https://pflow\.xyz/\?cid=z[1-9A-HJ-NP-Za-km-z]+`)
	breaks := map[string]struct {
		file, script string
		change       func(string) string
	}{
		"a chapter's link changed":  {"chapters/ch02-mathematics-of-flow.md", "trylinks.py", func(s string) string { return link.ReplaceAllString(s, "https://pflow.xyz/?cid=zother") }},
		"a chapter's block removed": {"chapters/ch01-why-petri-nets.md", "trylinks.py", func(s string) string { return s[:strings.Index(s, "<!-- Try it")] }},
		"a glossary link removed":   {"chapters/appendix-d-glossary.md", "trylinks.py", func(s string) string { return regexp.MustCompile(`(?m)^  \*Try it:\*.*$`).ReplaceAllString(s, "") }},
		"the triples edited":        {"tryit.nt", "trylinks.py", func(s string) string { return s[strings.Index(s, "\n")+1:] }},
		"llms.txt behind":           {"llms.txt", "genindex.py", func(s string) string { return link.ReplaceAllString(s, "https://pflow.xyz/?cid=zother") }},
	}
	for name, b := range breaks {
		dir := t.TempDir()
		if err := os.Mkdir(filepath.Join(dir, "chapters"), 0o755); err != nil {
			t.Fatal(err)
		}
		files, err := filepath.Glob("chapters/*.md")
		if err != nil || len(files) == 0 {
			t.Fatalf("no chapters: %v", err)
		}
		for _, f := range append(files, "trylinks.py", "genindex.py", "tryit.nt", "tryit.lock", "llms.txt", "outline.md") {
			text, err := os.ReadFile(f)
			if err != nil {
				t.Fatal(err)
			}
			if err := os.WriteFile(filepath.Join(dir, f), text, 0o644); err != nil {
				t.Fatal(err)
			}
		}
		if out, err := runPy(t, dir, b.script, "--check"); err != nil {
			t.Fatalf("the copy is not clean before the break: %s", out)
		}
		path := filepath.Join(dir, b.file)
		text, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		broken := b.change(string(text))
		if broken == string(text) {
			t.Fatalf("%s: the break changes nothing", name)
		}
		if err := os.WriteFile(path, []byte(broken), 0o644); err != nil {
			t.Fatal(err)
		}
		if out, err := runPy(t, dir, b.script, "--check"); err == nil {
			t.Errorf("%s is not found: %s", name, out)
		}
	}
}
