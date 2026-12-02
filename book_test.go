package book

import (
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

// The committed redirects.json must load: every target is a real chapter,
// no entry hides a live one, no chains.
func TestRedirectsValid(t *testing.T) {
	if _, err := Redirects(); err != nil {
		t.Fatal(err)
	}
}

func TestChapterStem(t *testing.T) {
	for in, want := range map[string]string{
		"/ch15-exponential-weights.html": "ch15-exponential-weights",
		"/ch15.html":                     "ch15",
	} {
		if got, ok := chapterStem(in); !ok || got != want {
			t.Errorf("chapterStem(%q) = %q, %v", in, got, ok)
		}
	}
	for _, bad := range []string{"ch15.html", "/a/b.html", "/ch15.md", "/.html"} {
		if _, ok := chapterStem(bad); ok {
			t.Errorf("chapterStem(%q) accepted", bad)
		}
	}
}

func TestChapterExists(t *testing.T) {
	if !chapterExists("ch15-identity-content-ids") {
		t.Error("ch15-identity-content-ids should exist")
	}
	// The old exponential-weights chapter was merged into ch13 and its URL redirects.
	if chapterExists("ch15-exponential-weights") {
		t.Error("ch15-exponential-weights should not exist (merged into ch13)")
	}
	if chapterExists("ch13-exponential-weights") {
		t.Error("ch13-exponential-weights should not exist")
	}
	// The Epilogue moved from 24 to 25 when the tense chapter took 24; its old URL redirects.
	if !chapterExists("ch25-epilogue") {
		t.Error("ch25-epilogue should exist")
	}
	if chapterExists("ch24-epilogue") {
		t.Error("ch24-epilogue should not exist (moved to ch25)")
	}
}

// A retired chapter URL must land on a page the sitemap lists, so a
// crawler following the redirect ends on an indexed page. (Redirects()
// itself already rejects dangling, shadowing and chained entries.)
func TestRedirectTargetsAreInSitemap(t *testing.T) {
	r, err := Redirects()
	if err != nil {
		t.Fatal(err)
	}
	stems := sitemapStems(t, Sources)
	for from, to := range r {
		if stem, _ := chapterStem(strings.SplitN(to, "#", 2)[0]); !stems[stem] {
			t.Errorf("%s -> %s: target not in sitemap", from, to)
		}
	}
	if len(r) == 0 {
		t.Error("redirects.json is empty")
	}
}

// Author identity, stamped on every HTML page through theme/head.hbs. The
// strings are byte-identical across the live properties (pflow.xyz,
// book.pflow.xyz, beats.bitwrap.io, cdn.stackdump.com, blog.stackdump.com;
// sim.pflow.xyz carried them until it was retired); change them everywhere or
// nowhere.
var authorIdentity = []string{
	`<meta name="author" content="Matt York">`,
	`<link rel="me" href="https://github.com/stackdump">`,
	`<link rel="me" href="https://blog.stackdump.com/">`,
}

// The template is the single place the lines come from: mdBook renders
// theme/head.hbs into every page it writes, including print.html, toc.html
// and 404.html, which seo-postprocess.py deliberately skips.
func TestHeadTemplateCarriesAuthorIdentity(t *testing.T) {
	b, err := os.ReadFile("theme/head.hbs")
	if err != nil {
		t.Fatal(err)
	}
	for _, line := range authorIdentity {
		if n := strings.Count(string(b), line); n != 1 {
			t.Errorf("theme/head.hbs has %d copies of %s, want 1", n, line)
		}
	}
}

// Build the book with mdBook and check the rendered pages, not just the
// template: a theme override that mdBook stops honouring would pass the test
// above and silently ship pages without the lines. Skipped where mdbook or
// mdbook-katex are not installed (make test treats mdbook as optional too).
func TestBuiltPagesCarryAuthorIdentity(t *testing.T) {
	for _, tool := range []string{"mdbook", "mdbook-katex"} {
		if _, err := exec.LookPath(tool); err != nil {
			t.Skipf("%s not installed", tool)
		}
	}
	out := filepath.Join(t.TempDir(), "html")
	cmd := exec.Command("mdbook", "build", "-d", out)
	if b, err := cmd.CombinedOutput(); err != nil {
		t.Fatalf("mdbook build: %v\n%s", err, b)
	}

	var pages []string
	err := filepath.WalkDir(out, func(path string, d fs.DirEntry, err error) error {
		if err == nil && !d.IsDir() && strings.HasSuffix(path, ".html") {
			pages = append(pages, path)
		}
		return err
	})
	if err != nil {
		t.Fatal(err)
	}

	// One of each page type, so a glob that matched nothing cannot pass.
	seen := map[string]bool{}
	for _, path := range pages {
		name := filepath.Base(path)
		switch {
		case strings.HasPrefix(name, "ch"):
			seen["chapter"] = true
		case strings.HasPrefix(name, "appendix-"):
			seen["appendix"] = true
		default:
			seen[name] = true
		}
		b, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		head, _, _ := strings.Cut(string(b), "</head>")
		for _, line := range authorIdentity {
			if n := strings.Count(head, line); n != 1 {
				t.Errorf("%s: %d copies of %s in <head>, want 1", name, n, line)
			}
		}
	}
	for _, want := range []string{"chapter", "appendix", "index.html", "preface.html", "print.html", "toc.html", "404.html"} {
		if !seen[want] {
			t.Errorf("built book has no %s page", want)
		}
	}
}
