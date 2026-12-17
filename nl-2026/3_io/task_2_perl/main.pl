use strict;
use warnings;
use utf8;
use open qw(:std :encoding(UTF-8));

sub signature {
    my ($text, $field) = @_;
    my (@types, @errors);
    for (my $i = 0; $i < length($text); $i++) {
        next unless substr($text, $i, 1) eq '%';
        if ($i + 1 == length($text)) {
            push @errors, "$field: incomplete % at position " . ($i + 1);
            last;
        }
        my $kind = substr($text, ++$i, 1);
        if ($kind eq '%') {
            next;
        } elsif ($kind =~ /^[sdf]$/) {
            push @types, $kind;
        } else {
            push @errors, "$field: invalid format %$kind at position $i";
        }
    }
    return (\@types, \@errors);
}

@ARGV == 2 or die "ERROR usage: perl main.pl messages.tsv report.tsv\n";
my ($source_path, $report_path) = @ARGV;
$source_path ne $report_path or die "ERROR report must be a separate file\n";
open my $input, '<', $source_path or die "ERROR cannot read $source_path: $!\n";
my $header = <$input>;
defined($header) or die "ERROR empty input\n";
$header =~ s/\r?\n\z//;
$header eq "id\tsource\ttranslation" or die "ERROR invalid header\n";
my (@issues, %seen);
my ($line, $rows, $bad_rows) = (1, 0, 0);
while (my $text = <$input>) {
    $line++;
    $rows++;
    $text =~ s/\r?\n\z//;
    my @columns = split /\t/, $text, -1;
    my @row_errors;
    my $id = '-';
    if (@columns != 3 || $columns[0] !~ /^[A-Za-z0-9_.-]+$/) {
        push @row_errors, 'expected id, source and translation';
    } else {
        ($id, my $source, my $translation) = @columns;
        push @row_errors, 'duplicate id' if $seen{$id}++;
        my ($left, $left_errors) = signature($source, 'source');
        my ($right, $right_errors) = signature($translation, 'translation');
        push @row_errors, @$left_errors, @$right_errors;
        unless (@$left_errors || @$right_errors) {
            my $count = @$left > @$right ? scalar(@$left) : scalar(@$right);
            for my $i (0 .. $count - 1) {
                my $number = $i + 1;
                if ($i >= @$left) {
                    push @row_errors, "extra argument $number (%$right->[$i])";
                } elsif ($i >= @$right) {
                    push @row_errors, "missing argument $number (%$left->[$i])";
                } elsif ($left->[$i] ne $right->[$i]) {
                    push @row_errors, "argument $number: expected %$left->[$i], got %$right->[$i]";
                }
            }
        }
    }
    $bad_rows++ if @row_errors;
    push @issues, map { "$line\t$id\t$_\n" } @row_errors;
}
close $input or die "ERROR cannot close input: $!\n";
open my $output, '>', $report_path or die "ERROR cannot write $report_path: $!\n";
print {$output} "line\tid\tissue\n", @issues;
close $output or die "ERROR cannot close report: $!\n";
print "Rows: $rows\nRows with errors: $bad_rows\nIssues: ", scalar(@issues), "\n";
exit(@issues ? 2 : 0);
