# itemcopy

A lightweight [Windower 4](https://www.windower.net/) addon for Final Fantasy XI that copies the name of the currently selected item to the Windows clipboard.

アイテムにカーソルを合わせてショートカットキーを押すだけで、アイテム名をクリップボードにコピーする Windower 4 用アドオンです。FFXIAH や FF11用語辞典などでアイテムを検索するときに便利です。

[日本語の説明](#日本語)

## Background and acknowledgements

The inspiration for itemcopy is **itemclip**, an addon that **よしざう** kindly developed for me. It made looking up FFXI items much easier by copying the names of newly acquired items to the clipboard.

itemcopy was created as a successor in spirit, with the same goal of making item lookups more convenient. It takes advantage of the item detail API in Windower to copy the name of the selected item on demand, including items that have not yet been acquired.

My sincere thanks to よしざう for creating itemclip and for generously taking the time to help me. Without that original addon, itemcopy would not exist.

## Features

- Copies Japanese or English item names.
- Works with items you do not own, as long as the game's item detail window is displayed.
- Copies only when explicitly requested. No automatic clipboard updates when items enter your inventory.
- No polling or packet requests.
- Does not copy while the game is out of focus.

## Installation

Requirements: Windower 4 with LuaCore, up-to-date resources, and support for `windower.get_item_display()`.

1. Download [itemcopy.lua](itemcopy.lua).
2. Create an `itemcopy` folder under Windower's `addons` directory and place the file inside it:

   ```text
   Windower/
   └── addons/
       └── itemcopy/
           └── itemcopy.lua
   ```

3. Add the following lines to `Windower/scripts/init.txt` to load the addon and register shortcuts automatically:

   ```text
   lua load itemcopy;
   bind ^%c itemcopy ja;
   bind ^~%c itemcopy en;
   ```

   Alternatively, run these commands in the in-game chat to use the addon immediately:

   ```text
   //lua load itemcopy
   //bind ^%c itemcopy ja
   //bind ^~%c itemcopy en
   ```

## Usage

Highlight an item so that its item detail window is visible, then press a shortcut. Paste the copied name into a browser or any other application.

| Shortcut (example) | Action |
| --- | --- |
| Ctrl+C | Copy the Japanese item name |
| Ctrl+Shift+C | Copy the English item name |

The shortcuts are configurable. The `%` modifier limits the binding to when the chat input box is closed.

### Commands

| Command | Action |
| --- | --- |
| `//itemcopy` | Copy the Japanese name (default) |
| `//itemcopy ja` | Copy the Japanese name |
| `//itemcopy en` | Copy the English name |
| `//itemcopy copy` | Copy the Japanese name |
| `//itemcopy inspect` | Display item ID, bag, index and English name for troubleshooting |

Use a key binding when entering a chat command would close the item detail window. For example, `bind ^%f10 itemcopy inspect;` assigns the diagnostic command to Ctrl+F10.

## Compatibility

A development version of itemcopy (then named itemclip2) was tested in the Japanese FFXI free trial client:

| Interface | Status |
| --- | --- |
| Inventory | Confirmed working |
| NPC shop | Confirmed working |
| Deeds of Heroism reward exchange | Confirmed working |
| Auction House | Not tested (unavailable in the free trial) |
| Other item menus | Not tested |

The addon reads the item ID from the currently displayed item details using `windower.get_item_display()`, looks up the localized name in Windower's resources, and writes it to the clipboard with `windower.copy_to_clipboard()`. It is not a general-purpose mouse-hover or screen-reading tool.

If no item details are displayed, or the item cannot be resolved, the clipboard is left unchanged. If the API is unavailable, an error message is shown in the chat log.

## 日本語

### 開発の経緯と謝辞

このアドオンの原点は、**よしざうさん**が以前、私のために開発してくださった **itemclip** というアドオンです。

itemclip は、かばんに入ったアイテムの名前をクリップボードにコピーしてくれるもので、FFXIのアイテムを調べる際に大変重宝していました。

itemcopy は、itemclip の「アイテム名を手軽にコピーして検索できるようにする」という発想を受け継ぎ、その後継にあたるものを目指して新たに作成したアドオンです。Windower のアイテム詳細取得機能を利用し、現在選択しているアイテムの名前を、必要なときにキー操作でコピーできるようにしました。

当時、私のために貴重な時間を割いて itemclip を開発してくださったよしざうさんに、この場を借りて心より感謝申し上げます。itemclip がなければ、このアドオンも生まれていなかったと思います。

### 概要

FFXIのアイテム名を、アイテムを所持しているかどうかに関係なく、必要なときだけクリップボードにコピーできます。

キー操作をしたときだけコピーするため、アイテムの入手によってクリップボードが自動的に上書きされることはありません。

### 導入方法

1. [itemcopy.lua](itemcopy.lua) を `Windower/addons/itemcopy/` に配置します。
2. `Windower/scripts/init.txt` に以下を追記します。

   ```text
   lua load itemcopy;
   bind ^%c itemcopy ja;
   bind ^~%c itemcopy en;
   ```

   ゲームを起動したまま設定する場合は、各行の先頭に `//` を付け、末尾のセミコロンを除いてゲーム内のチャットから実行します。

3. アイテムにカーソルを合わせて詳細欄を表示し、コピーしたい言語に対応するキーを押します。

| キー（設定例） | 機能 |
| --- | --- |
| Ctrl+C | 日本語名をコピー |
| Ctrl+Shift+C | 英語名をコピー |

コピーした名前は、ブラウザなどに貼り付けて検索できます。

### 動作確認

フリートライアル版で、itemcopy の開発版（当時の名称は itemclip2）にて以下の画面でアイテム名のコピーを確認しています。

- かばん内のアイテム一覧
- NPCショップの商品一覧
- ディード報酬の交換一覧

競売所はフリートライアル版では利用できないため未確認です。その他の画面も未検証です。アイテム詳細欄を取得できることが動作条件となります。

### 注意事項

- `windower.get_item_display()` に対応した Windower が必要です。
- キーの割り当ては一例です。他のアドオンと競合する場合は変更してください。
- FFXIの非公式アドオンです。利用にあたってはゲームの利用規約をご確認ください。

## Author

taururu（ChatGPTを利用して作成）

Version: 0.1.0
