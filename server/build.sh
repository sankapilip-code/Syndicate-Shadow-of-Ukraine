#!/bin/sh
# Збирає relay.jar. Підходить для Java 8 і новіших
cd "$(dirname "$0")" && rm -rf out && mkdir out && javac --release 8 -Xlint:-options -d out Relay.java &&
printf 'Main-Class: Relay\nPremain-Class: Relay\n' > m.txt && jar cfm relay.jar m.txt -C out . && rm -rf out m.txt
