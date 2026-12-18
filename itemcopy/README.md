# itemcopy

Final Fantasy XI / Windower 4 用の Lua アドオンです。

アイテムの詳細ウィンドウを表示中に、そのアイテム名をクリップボードにコピーします。

## インストール

以下の場所に配置してください。

```text
Windower4/addons/itemcopy/itemcopy.lua
```

Windower上でロードします。

```text
//lua l itemcopy
```

## 使い方

コピーしたいアイテムの詳細を表示した状態で、コマンドを実行します。

| コマンド | 内容 |
|---|---|
| `//itemcopy` | 日本語名をコピー |
| `//itemcopy ja` | 日本語名をコピー |
| `//itemcopy en` | 英語名をコピー |
| `//itemcopy inspect` | アイテムID・かばん・位置・英語名をチャット欄に表示（コピーはしません） |

## 仕様

- コマンドを実行したときだけ動作します。
- FFXIのウィンドウにフォーカスがないときは何もしません。
- サーバへのパケット送信や、ゲーム内コマンドの実行は行いません。
