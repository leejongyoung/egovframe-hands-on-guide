#!/usr/bin/env bash
set -euo pipefail
boot=${1:?Specify the Spring Boot version}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R boot-mvc/src "$work/"
sed "s|<version>4.2.1</version>|<version>$boot</version>|" boot-mvc/pom.xml > "$work/pom.xml"
for lab in lab11-2-mvc lab12-1-internationalization; do (
  # Keep the original Spring 5 project intact and compile its controllers for 17 first.
  mvn -B -ntp -f "$lab/pom.xml" -Dmaven.compiler.release=17 clean compile
  javap -verbose "$lab/target/classes/lab/web/HelloWorldController.class" | grep 'major version: 61'
  mvn -B -ntp -f "$work/pom.xml" -Dlab="$lab" -Dsource="$PWD/$lab/src/main" clean verify
  cd "$work"
  war=target/$lab.war
  unzip -Z1 "$war" > entries
  grep -Fx "WEB-INF/lib/spring-boot-$boot.jar" entries
  grep -E '^WEB-INF/lib/spring-core-7\.' entries
  java -jar "$war" --server.address=127.0.0.1 --server.port=0 > server.log 2>&1 &
  pid=$!
  trap 'status=$?; kill "$pid" 2>/dev/null || :; wait "$pid" || :; if ((status)); then cat server.log; fi' EXIT
  for ((i=0; i<90; i++)); do
    kill -0 "$pid"
    port=$(sed -nE 's/.*Tomcat started on port ([0-9]+).*/\1/p' server.log)
    [[ -n $port ]] && break
    sleep 1
  done
  base=http://127.0.0.1:${port:?Missing Tomcat port}
  curl -fsS --max-time 20 "$base/hello.do" | grep -F 'Hello SW Framework'
  curl -fsS --max-time 20 --data-urlencode 'name=실습' "$base/person.do" | grep -F 'NAME: 실습'
  if [[ $lab == lab12* ]]; then
    curl -fsS -c cookies "$base/person.do?lang=ko" | grep -F '회사'
    curl -fsS -b cookies "$base/person.do" | grep -F '회사'
    curl -fsS -b cookies "$base/person.do?lang=en" | grep -F 'COMPANY'
  fi
  echo "$lab $boot HTTP checks passed"
); done
