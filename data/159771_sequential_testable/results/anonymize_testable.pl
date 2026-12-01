#!/Users/endress/bin/perl

use strict;
use warnings;

use File::Slurper qw (read_text write_text);
use Digest::SHA qw (hmac_sha256_hex);
use File::Basename;

=pod

=head1 NAME

anonymize_testable - pseudonymize Testable Minds result files

=head1 SYNOPSIS

anonymize_testable [input_dir] [output_dir]

=head1 DESCRIPTION

Reads all files named *_M<digits>.csv in input_dir (default: .), replaces
every occurrence of the Testable Minds ID with HMAC-SHA256(salt, ID),
redacts the participant parameter in the link column, and writes the
renamed files to output_dir (default: input_dir).

The salt is read from ~/.secrets/type_token_sequential_salt.txt and must
never be committed. Re-linking hashes to Minds IDs is possible only with
the salt (recompute the HMAC for a candidate ID); no mapping file is written.

Keep the raw input files outside the repository (e.g., results.with_minds_ids/).

=cut


my $scriptDir = dirname(__FILE__);

my $inDir  = (@ARGV < 1) ? '.' : $ARGV[0];
my $outDir = (@ARGV < 2) ? $inDir : $ARGV[1];
$inDir  = "$scriptDir/$inDir"  unless $inDir  =~ m{^/};
$outDir = "$scriptDir/$outDir" unless $outDir =~ m{^/};

# Read secret salt
my $saltFile = "$ENV{HOME}/.secrets/type_token_sequential_salt.txt";
my $salt = read_text($saltFile)
  or die "Cannot read salt file $saltFile: $!";
$salt =~ s/\s+//g;
die "Salt is empty" unless length $salt;

opendir (DIR, $inDir) or die "Cannot open $inDir: $!";
my @files = grep(/\_M\d+\.csv$/, readdir(DIR));
closedir (DIR);

foreach my $oldFile (@files){

  my ($oldId) = $oldFile =~ /\_(M\d+)\.csv$/;
  my $newId = hmac_sha256_hex($oldId, $salt);

  my $content = read_text("$inDir/$oldFile");

  # Redact the participant parameter in the link, then replace all other occurrences
  $content =~ s/participant=\Q$oldId\E/participant=REDACTED/g;
  $content =~ s/\Q$oldId\E/$newId/g;

  die "Raw ID still present in $oldFile" if $content =~ /\bM\d{6}\b/;

  (my $newFile = $oldFile) =~ s/\Q$oldId\E/$newId/;
  write_text("$outDir/$newFile", $content);
}
