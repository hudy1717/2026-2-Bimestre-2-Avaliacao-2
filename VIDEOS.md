# Gravação das demonstrações

Grave cinco vídeos independentes. Na raiz do projeto, confira o Docker Desktop e construa a imagem uma vez.

```sh
docker info
docker build -t atividade-so-22 .
```

Em cada gravação, deixe visíveis o comando no terminal, as mensagens que ilustram a regra do cenário e o resultado final. Rode um comando por vídeo. [Playlist publicada no YouTube](https://www.youtube.com/playlist?list=PLC32Ja9Hl1OY).

## 1. Jantar dos filósofos

```sh
docker run --rm atividade-so-22 mix demonstrar filosofos
```

- **Resultado esperado.** Cinco filósofos completam três refeições cada.
- **Mostre no terminal.** Um pedido de garfos, a concessão do par, a liberação e a linha final `Jantar encerrado` com os totais por filósofo.

## 2. Produtor e consumidor

```sh
docker run --rm atividade-so-22 mix demonstrar produtor-consumidor
```

- **Resultado esperado.** O buffer entrega 12 itens e todos os consumidores encerram.
- **Mostre no terminal.** Produções, retiradas e ocupação do buffer. Quando aparecerem, destaque `Buffer vazio` e `Buffer cheio`. Deixe a linha `Itens consumidos: 12` visível.

## 3. Leitor e escritor

```sh
docker run --rm atividade-so-22 mix demonstrar leitor-escritor
```

- **Resultado esperado.** O contador chega a 6, com três incrementos de cada um dos dois escritores.
- **Mostre no terminal.** Um trecho com mais de um leitor ativo, o início de uma escrita com `Leitores ativos: 0` e a linha `Valor final: 6`.

## 4. Barbeiro dorminhoco

```sh
docker run --rm atividade-so-22 mix demonstrar barbeiro
```

- **Resultado esperado.** O resumo contabiliza sete clientes. Na validação Docker, quatro foram atendidos e três foram rejeitados. A divisão pode variar com a ordem das chegadas.
- **Mostre no terminal.** O barbeiro dormindo, as chegadas, a ocupação das três cadeiras, uma eventual rejeição e o fim de um corte. Mantenha o resumo final da barbearia visível.

## 5. Testes automatizados

```sh
docker run --rm atividade-so-22 mix test
```

- **Resultado esperado.** `15 tests, 0 failures`.
- **Mostre no terminal.** O comando, a saída do ExUnit e a linha de resumo. A semente e o tempo podem variar.
