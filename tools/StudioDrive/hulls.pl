# the outline of every moulded leg piece, from the forge's OBJ files: the vertices furthest out in 60 directions, as shares of
# the piece's size, in the MeshPart's own axes (the importer turns a mesh half way round). Keyed by its size. Read by cli_sweep.luau.
#   perl hulls.pl path/to/KneeMeshes.obj ... > hulls.luau
my (%v, $n);
while (<>) { s/\r//; if (/^[og]\s+(\S+)/) { $n = $1 } elsif (/^v\s+(\S+)\s+(\S+)\s+(\S+)/) { push @{ $v{$n} }, [$1, $2, $3] } }
my @dirs; for my $i (0 .. 59) { my $y = 1 - 2 * ($i + 0.5) / 60; my $r = sqrt(1 - $y * $y); my $a = $i * 2.399963; push @dirs, [$r * cos($a), $y, $r * sin($a)] }
my %out;
for my $m (sort keys %v) {
	my (@lo, @hi); for my $p (@{ $v{$m} }) { for (0 .. 2) { $lo[$_] = $p->[$_] if !defined $lo[$_] || $p->[$_] < $lo[$_]; $hi[$_] = $p->[$_] if !defined $hi[$_] || $p->[$_] > $hi[$_] } }
	my @s = map { $hi[$_] - $lo[$_] } 0 .. 2; my $key = join ",", map { sprintf "%.2f", $_ } @s;
	for my $d (@dirs) { my ($best, $at) = (-1e9); for my $p (@{ $v{$m} }) { my $k = $p->[0] * $d->[0] + $p->[1] * $d->[1] + $p->[2] * $d->[2]; ($best, $at) = ($k, $p) if $k > $best }
		my @q = map { ($at->[$_] - ($hi[$_] + $lo[$_]) / 2) / $s[$_] } 0 .. 2; $out{$key}{ sprintf "{%.3f,%.3f,%.3f}", -$q[0], $q[1], -$q[2] } = 1 }
}
print "_G.HULLS_BY_SIZE = {\n"; for (sort keys %out) { print "[\"$_\"]={", join(",", sort keys %{ $out{$_} }), "},\n" } print "}\n";
