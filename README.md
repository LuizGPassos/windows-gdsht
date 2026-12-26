# Windows Good Shit

Atalhos para usar os desktops virtuais do Windows com um fluxo de trabalho inspirado no Linux.

| Atalho | Ação |
| --- | --- |
| `Win + Enter` | Abre o Windows PowerShell. |
| `Win + 1` a `Win + 9` | Abre o workspace correspondente, criando-o se necessário. Ao sair de um workspace sem janelas detectadas, o script remove o desktop virtual. |
| `Win + Q` | Fecha a janela ativa e pode forçar o encerramento do processo se ela não responder. Salve seu trabalho antes de usar. |

Os atalhos substituem os atalhos nativos do Windows para essas combinações enquanto o script estiver rodando. Na primeira execução, o script renomeia até nove desktops existentes para `Workspace 1`, `Workspace 2` etc. Esses nomes identificam os workspaces mesmo quando a ordem muda; não os altere manualmente se quiser preservar os atalhos.

## Instalação

1. Instale o [AutoHotkey v2](https://www.autohotkey.com/) de 64 bits.
2. Baixe a `VirtualDesktopAccessor.dll` das [releases oficiais](https://github.com/Ciantic/VirtualDesktopAccessor/releases), escolhendo uma versão compatível com sua build do Windows 11.
3. Coloque a DLL na mesma pasta que `atalhos.ahk` e execute o script.
4. Para iniciar com o Windows, abra `shell:startup` com `Win + R` e coloque um **atalho para o script** nessa pasta.

O `settings.ini` é criado localmente na primeira execução. A DLL não é distribuída neste repositório.
