package hub

import (
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"
)

func TestPinnedModels(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer k" {
			w.WriteHeader(401)
			return
		}
		// Shape of llama-swap's GET /api/profiles (zaphod, 2026-11-05).
		w.Write([]byte(`{"active":null,"profiles":[{"id":"training","description":"x",
			"pins":{"flint":"","coder":"","chat-teacher":""}},{"id":"image-mode","pins":{"coder-2":"coder"}}]}`))
	}))
	defer srv.Close()
	l := LS{"test", srv.URL, "k"}
	got, err := l.PinnedModels("training")
	if err != nil {
		t.Fatal(err)
	}
	if want := []string{"chat-teacher", "coder", "flint"}; !reflect.DeepEqual(got, want) {
		t.Fatalf("pins %v, want %v", got, want)
	}
	if _, err := l.PinnedModels("missing"); err == nil {
		t.Fatal("missing profile: want an error")
	}
	if a, _ := l.ActiveProfile(); a != "none" {
		t.Fatalf("active %q, want none", a)
	}
}

func TestMemFree(t *testing.T) {
	cases := []struct {
		only  string
		cards []int64
		avail int64
		want  bool
	}{
		{"", []int64{3000, 8192}, 102400, true},
		{"", []int64{3000, 8193}, 102400, false}, // card 2 over 8 GB
		{"", []int64{3000, 3000}, 102399, false}, // marvin under 100 GB
		{"", []int64{-1, 3000}, 110000, false},   // card unreadable
		{"", []int64{3000, 3000}, -1, false},     // marvin unreachable
		{"zaphod", []int64{3000, 3000}, 11000, true},  // --only zaphod: marvin's big may stay loaded
		{"zaphod", []int64{3000, 9000}, 110000, false}, // --only zaphod: card 2 still counts
		{"marvin", []int64{30000, 26000}, 102400, true}, // --only marvin: zaphod's cards may stay full
		{"marvin", []int64{3000, 3000}, -1, false},
	}
	for _, c := range cases {
		tm := &TrainingMode{Only: c.only}
		if got := tm.memFree(c.cards, c.avail); got != c.want {
			t.Errorf("only %q: memFree(%v, %d) = %v, want %v", c.only, c.cards, c.avail, got, c.want)
		}
	}
}

func TestTargets(t *testing.T) {
	tm := &TrainingMode{Hosts: []LS{{"zaphod", "", ""}, {"marvin", "", ""}}}
	for only, want := range map[string][]string{"": {"zaphod", "marvin"}, "zaphod": {"zaphod"}, "marvin": {"marvin"}} {
		tm.Only = only
		var got []string
		for _, h := range tm.targets() {
			got = append(got, h.Name)
		}
		if !reflect.DeepEqual(got, want) {
			t.Errorf("only %q: targets %v, want %v", only, got, want)
		}
	}
	if _, err := NewTrainingMode("/nonexistent", "", "", nil, false, "both"); err == nil {
		t.Error("--only both: want an error")
	}
}
