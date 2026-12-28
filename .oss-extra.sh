set -e
go version
SPEC=modules/openapi-generator/src/test/resources/3_0/go/clashing-parameter-names.yaml
curl -sSfLo /tmp/old.jar https://repo1.maven.org/maven2/org/openapitools/openapi-generator-cli/7.28.0/openapi-generator-cli-7.28.0.jar
for v in old new; do
  jar=/tmp/old.jar; [ $v = new ] && jar=modules/openapi-generator-cli/target/openapi-generator-cli.jar
  java -jar $jar generate -i $SPEC -g go --additional-properties=withGoMod=true --git-user-id x --git-repo-id y -o /tmp/$v > /tmp/$v.log 2>&1
  echo "=== $v: go vet"; (cd /tmp/$v && rm -rf test && go mod tidy 2>&1 | tail -2; go vet . 2>&1 | head -20) || true
done
cat > /tmp/new/zz_test.go <<'G'
package openapi
import ("context";"fmt";"net/http";"net/http/httptest";"testing")
func TestReq(t *testing.T){
  s:=httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter,q *http.Request){ fmt.Println("REQUEST",q.URL.String(),"ctx="+q.Header.Get("ctx")); w.Header().Set("Content-Type","application/json"); fmt.Fprint(w,"\"ok\"") })); defer s.Close()
  c:=NewConfiguration(); c.Servers=ServerConfigurations{{URL:s.URL}}
  v,_,err:=NewAPIClient(c).DefaultAPI.GetItem(context.Background(),"p1").R("q1").Ctx("h1").Other("o1").Execute()
  fmt.Println("RESULT",v,err); if err!=nil {t.Fatal(err)}
}
G
cd /tmp/new && go test -run TestReq -v . 2>&1 | tail -8
sed -n '/^```go/,/^```/p' docs/DefaultAPI.md | head -40
