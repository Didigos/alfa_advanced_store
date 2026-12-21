# alfa_advanced_store

Lojas de departamento e conveniência para FiveM. A staff monta as lojas dentro do jogo, jogadores e organizações podem comprar e administrar a própria loja, funcionários atendem no **caixa (PDV)** com fila e desconto por cargo, o estoque é reposto pelo **atacadista** (entrega automática ou missão em que o funcionário busca as caixas com o próprio veículo) e as lojas podem ser **roubadas** (caixa e cofre, com aviso à polícia).

**Funciona com:** vRP, QBCore, Qbox e ESX (detecta sozinho), com ou sem ox_inventory, e base própria pelo `bridge/custom.lua`. **Precisa de:** oxmysql. Organizações do `alfa_orgs` são reconhecidas sozinhas.

*English below.*

## Instalação

1. Coloque a pasta `alfa_advanced_store` em `resources` e adicione `ensure alfa_advanced_store` **depois** da sua base e do `oxmysql` (e do `alfa_orgs`, se usar).
2. As tabelas `alfa_advanced_store_*` são criadas sozinhas no primeiro start. Se o seu usuário do banco não puder criar tabelas, rode o `install.sql`.
3. Ajuste o `config/config.lua`: idioma (`Config.Locale`), moeda, quem é staff (`Config.Admin`), grupos da polícia, o aviso à polícia (`Config.PoliceAlert`) e o lugar do atacadista (`Config.Wholesale`).
4. Entre no jogo e use `/lojasadmin` → **Nova loja**. A loja nasce **pausada** onde você está, com os produtos do modelo escolhido. Marque os pontos em **Locais**, confira os produtos e ligue.

### Quem é staff

Quem tem a ace `alfa_advanced_store.admin` (`add_ace group.admin alfa_advanced_store.admin allow` no server.cfg) ou o grupo de staff da base em `Config.Admin` (vRP: grupo `Admin`; QBCore/Qbox: permissão `admin`/`god`; ESX: `admin`/`superadmin`).

### vRP

- Dinheiro na mão é o item `dollars` e o dinheiro sujo do roubo é `dollarsz` (`Config.VrpMoneyItem` / `Config.VrpDirtyItem`). Banco pelo `vRP.GetBank` / `PaymentBank` / `GiveBank`.
- Pagamento em **Cartão** pede o item `creditcard` (`Config.CardItem`) e desconta do banco.
- Nomes e pesos dos itens vêm de `itemList()` da base.
- Imagens dos produtos, nesta ordem: link colado no produto em `/lojasadmin > Produtos` → `Config.ItemImage` (ex.: `https://seu-cdn.com/itens/{name}.png` para Fivemanager, Cloudflare R2 etc.; `{name}` = código do item, `{index}` = imagem que o inventário guarda) → pasta do inventário (`Config.InventoryImages`, já pronta para vRP, ox_inventory e qb-inventory). Com `Config.ItemImage` vazio, usa a pasta do inventário. Se uma imagem não carregar, a tela tenta a pasta do inventário e, por último, mostra um ícone de caixa: nada quebra se faltar imagem.
- Polícia em serviço: `vRP.HasService(passaporte, "Police")` para cada grupo de `Config.PoliceGroups`.

## Comandos

| Comando | Quem | O quê |
| --- | --- | --- |
| `/lojasadmin` | staff | painel da staff (tablet) |
| `/minhaloja` | dono e funcionários | tablet da loja de qualquer lugar |
| F7 (ou `/cancelarentrega`) | entregador | desiste da missão de entrega (a tecla muda em `Config.DeliveryCancelKey` e cada jogador pode trocar em Configurações › Teclas › FiveM) |

No mundo: **E** no atendente abre a loja. Cada loja pode ter várias **registradoras**: nelas o cliente compra (**E**), quem pode vender vê **E** = abrir o caixa e **G** = comprar, e cada registradora tem a sua fila. Com **arma de fogo na mão**, a até 1,5 m de uma registradora ou do cofre, aparece a opção de roubar; cada registradora tem o seu tempo de espera entre roubos. Quando a polícia é avisada, toca um **alarme** na loja (todos por perto ouvem). A staff escolhe o som numa lista, testa com "Testar som" e define a duração e a distância na aba Roubo. A lista fica em `Config.Alarms`: sons de DLC do GTA (os do jogo base, como sinos e buzinas, não tocam fora das missões) e arquivos próprios em `web/sounds/` (campainha de loja, sirene e bipe, criados para o script), que tocam pela interface com volume que diminui com a distância. Para usar outro arquivo, coloque o .ogg em `web/sounds/` e adicione uma linha com `file`.

## O que o jogador vê

- **Loja:** departamentos, busca, favoritos, "Comprar de novo" (última compra), carrinho com peso, pagamento em dinheiro, débito ou cartão, saldo antes e depois. Com alguém no caixa o botão vira **Levar ao caixa** (entra na fila); sem ninguém, **Pagar** no autoatendimento (se a loja deixar). Aba **Vender para a loja** para itens que a loja compra.
- **Caixa (PDV):** fila de clientes, itens de cada um, desconto até o limite do cargo, forma de pagamento, **Cobrar cliente** (o cliente aceita ou recusa na tela dele) ou mandar para o autoatendimento. Vendas e comissão do turno.
- **Tablet da loja** (`/minhaloja` ou "Gerenciar" dentro da loja), conforme o cargo:
  - Visão geral: vendas de hoje, 7 dias, lucro estimado, cofre, gráfico, mais vendidos, acabando.
  - Estoque e pedidos: estoque, preço dentro da faixa que a cidade deixa, promoção por horas, pedido ao atacadista (automático com frete ou buscando no atacadista).
  - Entregas: pedidos esperando entregador. O entregador vai ao atacadista com o próprio veículo, leva as caixas da pilha até o porta-malas, uma a uma, dirige até a doca da loja, tira cada caixa e coloca na doca, tudo com animação. Se o pedido não couber no veículo, ele volta para buscar o resto. Se o veículo com as caixas sumir ou for destruído, a entrega é cancelada. Ganha por caixa, pago pelo cofre. Com `Config.Wholesale.manualLoad = false`, ele para o veículo no ponto do fornecedor e o carregamento vira uma barra rápida.
  - Veículos aceitos: `Config.DeliveryVehicles`. Com `models` vazio, aceita qualquer carro e a capacidade vem da classe (motos, bicicletas, barcos e aeronaves não servem). Preenchido, só aceita os modelos da lista, ex.: `{ speedo = 20, burrito = 15 }` (número = caixas que cabem).
  - Equipe: comissão da loja, contratar por passaporte, cargo, comissão de cada um, demitir, e a tabela do que cada cargo pode fazer (só o Dono muda).
  - Financeiro: cofre (sacar/depositar), vendas, movimentos e **Devolver loja** para a cidade.

### Cargos padrão

| Cargo | Vende | Estoque | Pedidos | Entregas | Preços | Equipe | Saca | Desconto |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Dono | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 100% |
| Gerente | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | | 20% |
| Estoquista | | ✓ | ✓ | ✓ | | | | 0% |
| Caixa | ✓ | | | ✓ | | | | 10% |

Mude em `Config.Roles` (padrão das lojas novas) ou no tablet de cada loja.

### Loja de organização

Quando uma organização compra, os líderes viram **Donos** e o 2º nível vira **Gerente** (`Config.OrgOwnerLevel` / `Config.OrgManagerLevel`). Com o `alfa_orgs` o líder vem de `GetOrgByGroup`; sem ele, vale o nível do grupo na base. O cofre da loja é separado do cofre da org.

### Dinheiro

- Loja da cidade: o dinheiro das vendas some (sumidouro da economia).
- Loja de jogador: venda → cofre da loja, menos imposto (`purchasable.tax`, vai para `Config.PayTax`) e comissão.
- Comissão (o Dono escolhe no tablet, aba Equipe):
  - **Só quem está no caixa:** quem cobra a venda ganha a comissão dele (definida em cada funcionário, até `commissionMax`).
  - **Equipe online:** cada venda (no caixa ou no autoatendimento) separa uma % (até `commissionMax`) e divide igual entre os funcionários online. A staff define o raio em "Venda e dono" (`teamRadius`, padrão 150 m; 0 = qualquer lugar).
- O dono perde a loja depois de N dias sem estoque ou sem a equipe abrir o tablet (`lostAfterDays` / `inactiveDays`). Ela volta para a cidade.

## Painel da staff

| Aba | O quê |
| --- | --- |
| Lojas | lista com dono, recursos ligados e faturamento de 7 dias; **Nova loja** a partir de um modelo |
| Editar loja | **Geral** (nome, horário, pagamentos, grupos que podem comprar, blip) · **Locais** (até 10 por loja: atendente, cofre, doca e até 10 registradoras, marcados no jogo com E) · **Produtos** (departamentos, item, preço base, custo, estoque máx., preço de recompra, grupos) · **Venda e dono** (à venda, preço, imposto, faixa de preço, comissão, regras de perda, trocar dono) · **Caixa e reposição** · **Roubo** (inclui o alarme da loja) |
| Registros | vendas, pedidos, equipe, preços, cofre, dono, roubos e ações da staff, com filtro |
| Configurações | lojas por jogador e por org, blips no mapa, dias de registro |

Apagar loja e trocar dono pedem motivo e ficam nos registros.

## Modelos

`Config.Models` traz conveniência, mercado, ferramentas, farmácia, eletrônicos, armas, pesca e ilegal, com departamentos, produtos de exemplo, blip e NPC. **Confira os nomes dos itens**: eles precisam existir no seu inventário (o painel não salva item que não existe).

## API (server)

```lua
exports["alfa_advanced_store"]:OpenShop(source, shopId, locationId)   -- abre sem conferir distância
exports["alfa_advanced_store"]:GetShop(shopId)                        -- tabela da loja
exports["alfa_advanced_store"]:GetShops()                             -- lista resumida
exports["alfa_advanced_store"]:AddStock(shopId, item, amount)
exports["alfa_advanced_store"]:SetPrice(shopId, item, price)
exports["alfa_advanced_store"]:GetRole(shopId, passport)              -- "owner" | "manager" | ... | nil
exports["alfa_advanced_store"]:AddVault(shopId, amount)               -- negativo tira
exports["alfa_advanced_store"]:AddHook("beforeBuy", function(ctx)     -- { source, id, shop, lines, total, method }
    return true                                                       -- ou false, "motivo"
end)
exports["alfa_advanced_store"]:AddHook("beforeRobbery", function(ctx) -- { source, id, shop, kind }
    return true
end)
```

Eventos (server, `AddEventHandler`): `alfa_advanced_store:purchase`, `:sold`, `:restocked`, `:robbery`, `:ownerChanged`.

## Interface

React + Vite em `src/`, compilada em `web/` (já vem compilada). Para mudar: `npm install` e `npm run build`. Para ver no navegador: `npm run dev` e abra `?view=shop`, `pos`, `manage`, `admin` ou `hud`. Tema claro por padrão com botão para o escuro (cada jogador escolhe). Logo do servidor em `Config.Brand`.

Arquivos abertos na versão protegida (escrow): `config/`, `locales/`, `bridge/`, `install.sql`.

---

## English

Department and convenience stores for FiveM (vRP, QBCore, Qbox, ESX, custom). Staff build stores in game (`/lojasadmin`), players and organizations can buy and run them (`/minhaloja`), employees work a **POS register** with a queue and role-based discounts, stock is restocked from the **wholesaler** (automatic delivery or a mission where the employee picks up the crates with their own vehicle), and stores can be **robbed** (register and safe, with police alert).

1. Drop `alfa_advanced_store` in `resources`, `ensure` it after your framework and `oxmysql`.
2. Tables are created on first start (or run `install.sql`).
3. Set `Config.Locale = "en"` and review `config/config.lua` (admin, police, wholesaler, models; make sure item names exist in your inventory).
4. In game: `/lojasadmin` → New store. It is created paused where you stand; mark the points under Locations and turn it on.

API, hooks and events are listed above. The UI is translated through `locales/en.lua` (`ui` table, keyed by the Portuguese text).
