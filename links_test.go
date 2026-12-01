package book

import (
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"testing"
)

// Internal links are held by structure, not by reading: every
// [text](file.md#anchor) in chapters/*.md must point at a chapter file that
// exists and, when it carries an anchor, at a heading id that the built page
// really has. The ids are read from mdBook's own output, so the test cannot
// disagree with the renderer about how a heading becomes an id. A link whose
// text says "Chapter N" must point at the chapter numbered N. Skipped where
// mdbook or mdbook-katex are not installed (as the author-identity test is).
var (
	mdLink      = regexp.MustCompile(`\]\(([A-Za-z0-9_-]+\.md)(#[^)\s]*)?\)`)
	chapterText = regexp.MustCompile(`\[Chapters? (\d+)\b[^\]]*\]\(ch(\d+)-[a-z0-9-]+\.md`)
	htmlID      = regexp.MustCompile(`\bid="([^"]+)"`)
	codeFence   = regexp.MustCompile("^\\s*```")
)

func TestInternalLinksResolve(t *testing.T) {
	for _, tool := range []string{"mdbook", "mdbook-katex"} {
		if _, err := exec.LookPath(tool); err != nil {
			t.Skipf("%s not installed", tool)
		}
	}
	out := filepath.Join(t.TempDir(), "html")
	if b, err := exec.Command("mdbook", "build", "-d", out).CombinedOutput(); err != nil {
		t.Fatalf("mdbook build: %v\n%s", err, b)
	}

	ids := map[string]map[string]bool{} // "ch01-why-petri-nets.md" -> set of ids
	err := filepath.WalkDir(out, func(path string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() || !strings.HasSuffix(path, ".html") {
			return err
		}
		b, rerr := os.ReadFile(path)
		if rerr != nil {
			return rerr
		}
		set := map[string]bool{}
		for _, m := range htmlID.FindAllStringSubmatch(string(b), -1) {
			set[m[1]] = true
		}
		ids[strings.TrimSuffix(filepath.Base(path), ".html")+".md"] = set
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}

	files, err := filepath.Glob("chapters/*.md")
	if err != nil || len(files) == 0 {
		t.Fatalf("no chapters found: %v", err)
	}
	sort.Strings(files)
	var bad []string
	for _, f := range files {
		if filepath.Base(f) == "SUMMARY.md" {
			continue
		}
		b, rerr := os.ReadFile(f)
		if rerr != nil {
			t.Fatal(rerr)
		}
		inFence := false
		for i, line := range strings.Split(string(b), "\n") {
			if codeFence.MatchString(line) {
				inFence = !inFence
			}
			if inFence {
				continue
			}
			where := f + ":" + strconv.Itoa(i+1) + ": "
			for _, m := range mdLink.FindAllStringSubmatch(line, -1) {
				target, frag := m[1], strings.TrimPrefix(m[2], "#")
				set, ok := ids[target]
				if !ok {
					bad = append(bad, where+"no chapter "+target)
					continue
				}
				if frag != "" && !set[frag] {
					bad = append(bad, where+target+" has no anchor #"+frag)
				}
			}
			for _, m := range chapterText.FindAllStringSubmatch(line, -1) {
				if strings.TrimLeft(m[1], "0") != strings.TrimLeft(m[2], "0") {
					bad = append(bad, where+"link text says Chapter "+m[1]+" but points at ch"+m[2])
				}
			}
		}
	}
	for _, s := range bad {
		t.Error(s)
	}
}
