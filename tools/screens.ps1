param([string]$Exe, [string]$Out)

. $PSScriptRoot/ui.ps1 -Exe $Exe -Out $Out

Start-App

Step "Пустое окно" { Shot "start" }

Step "Загрузка списка" {
    Click btnLoad 2500
    $rows = (Get-Rows dgItems).Count
    if ($rows -ne 3) { throw "строк $rows, ожидалось 3" }
    Shot "list"
}

Step "Поиск" {
    Type-Text txtSearch "Туфли"
    Click btnLoad 2500
    Select-Row dgItems 0
    Shot "search"
}

Step "Сообщение" {
    Click btnHello
    Shot "message"
    Close-Message
}

Finish
