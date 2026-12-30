# booknoir

自分の蔵書を、表紙の並ぶ棚で眺めるための Rails アプリ。選んだ本だけの公開リストも作れる。

## ローカルで動かす

```bash
mise trust && mise install
BOOKNOIR_EMAIL=you@example.com BOOKNOIR_PASSWORD=... bin/setup --skip-server
bin/rails db:seed
bin/rails server
```

最初のユーザは、上の2つの環境変数を付けて `bin/rails db:seed` を実行すると作られる（開発環境だけ）。
パスワードの再設定は Rails console で行う。

## デプロイ (Kamal)

サーバやドメインの実際の値はコミットしない。見本をコピーして埋める。

```bash
cp config/deploy.yml.sample config/deploy.yml
cp .kamal/secrets.sample .kamal/secrets
```

### 初回

1. `proxy.host` のドメインの DNS (A レコード) をサーバに向ける。証明書は kamal-proxy が取る
2. 同じサーバで他の Kamal アプリが動いているなら、共用の kamal-proxy の版を確かめる

   ```bash
   bin/kamal proxy details
   ```

   kamal 2.13 は v0.10.5 以上を要求し、古いと次の `setup` が途中で止まる。古ければ先に更新する。
   **proxy を共用する全アプリが短時間止まる。**

   ```bash
   bin/kamal proxy reboot
   ```

3. `bin/kamal setup`
4. `bin/kamal console` で最初のユーザを作る

   ```ruby
   User.create!(email_address: "you@example.com", password: IO.console.getpass("Password: "))
   ```

2回目からは `bin/kamal deploy`。データベースと表紙の画像は `booknoir_storage` ボリュームに入る。

### Delicious Library 3 の取り込み

個人の蔵書データなので、リポジトリには入れない (`*.deliciouslibrary*` は gitignore 済み)。

1. Delicious Library を終了し、1つのファイルにまとめる（WAL の内容も入る）

   ```bash
   sqlite3 "<元の .deliciouslibrary3>" "VACUUM INTO 'import.deliciouslibrary3'"
   ```

2. サーバに送り、動いているコンテナに入れる

   ```bash
   scp import.deliciouslibrary3 <ssh-user>@<server>:
   ssh <ssh-user>@<server> 'docker cp import.deliciouslibrary3 $(docker ps -q -f label=service=booknoir -f label=role=web):/tmp/ && rm import.deliciouslibrary3'
   ```

3. 本、openBD での補完、表紙の順に取り込む。何度実行しても重複しない

   ```bash
   bin/kamal app exec --reuse "bin/rails booknoir:import:delicious LIBRARY=/tmp/import.deliciouslibrary3"
   bin/kamal app exec --reuse "bin/rails booknoir:import:enrich"
   bin/kamal app exec --reuse "bin/rails booknoir:import:delicious_covers LIBRARY=/tmp/import.deliciouslibrary3"
   ```

コンテナの `/tmp` に置いたファイルは、次のデプロイで古いコンテナと一緒に使われなくなる。
