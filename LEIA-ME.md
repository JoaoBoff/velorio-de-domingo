# Velório de Domingo

Jogo de cartas de humor pesado para 3 a 10 pessoas, no navegador (PC e celular).

- `jogo/`: cliente em Godot 4.8
- `servidor/`: salas e regras em Node, e também entrega o jogo pronto (`servidor/public`)
- `servidor/baralho.json`: cartas que vêm com o jogo
- `arte/gerar.py`: esculpe o boneco e as pessoas da plateia

No cliente, `mesa.gd` é a cena 3D (circo, plateia, bonecos, cartas na mesa), `main.gd` são as telas por cima dela e `recorte.gd` é o papel recortado dos botões e painéis. Para trocar o boneco, muda `jogo/modelos/corpo.obj` e `cabeca.obj`: ele olha para -Z, com os pés em y = 0.

## Roleta

Toda rodada começa com a roleta, que sorteia uma regra para a mesa (nunca a mesma duas vezes seguidas). As regras estão na lista `REGRAS`, em `servidor/jogo.js`. Para tirar uma do jogo, basta apagar a linha dela.

## Tempo

Cada jogada (jogar, passar carta, votar ou julgar) tem 20 segundos. Quando o tempo acaba, vale a carta que a pessoa já tinha marcado; se não marcou, o jogo sorteia por ela. Os tempos são `TEMPO_JOGADA` e `TEMPO_ROLETA`, em `servidor/jogo.js`.

## Rodar no PC

    cd servidor
    npm ci
    npm start

Abre http://localhost:3000. Para testar sozinho, cria uma sala e completa com robôs:

    node ferramentas/robos.js CODIGO 3

Testes: `npm test`.

## Depois de mexer no Godot

Exporta de novo (preset "Web"), que grava em `servidor/public`:

    godot --headless --path jogo --export-release Web

## Publicar no Coolify

1. Sobe esta pasta para um repositório Git. `servidor/public` precisa ir junto, porque o Docker não exporta o Godot.
2. No Coolify: novo recurso, a partir do repositório, Build Pack **Dockerfile**.
3. Porta exposta: **3000**. Verificação de saúde: `/saude`.
4. Põe um domínio com **https://**. O WebSocket usa o mesmo domínio, em `/ws`.
5. Mantém **uma réplica só**: as salas ficam na memória do servidor. Um novo deploy encerra as partidas em andamento.

Não há banco de dados. As cartas de cada pessoa ficam guardadas no navegador dela.

As cartas de resposta podem ter imagem. O navegador reduz a foto para um JPEG de até 512 px e guarda junto com as cartas. Ao entrar numa sala, ele envia as imagens ao servidor, que as mantém só na memória, enquanto a sala existir (até 60 por pessoa, 150 KB cada, 256 MB no total).
