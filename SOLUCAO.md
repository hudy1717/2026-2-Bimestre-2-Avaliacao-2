# Atividade 2.2 — Concorrência em Elixir

Quatro demonstrações com processos da BEAM, troca de mensagens e coordenadores `GenServer`. O projeto usa Mix e ExUnit e não requer dependências externas.

## Executar com Mix

Use Elixir 1.19 e Erlang/OTP 27 ou uma combinação compatível. Execute na raiz do projeto. No PowerShell, `mix.bat` pode ser usado no lugar de `mix`.

```sh
mix demonstrar
mix demonstrar filosofos
mix demonstrar produtor-consumidor
mix demonstrar leitor-escritor
mix demonstrar barbeiro
mix test
```

`mix demonstrar` e `mix demonstrar todos` executam as quatro demonstrações, uma após a outra. Dentro de cada demonstração os participantes rodam em processos concorrentes. As mensagens no terminal mostram a ordem observada, que pode variar.

As funções `executar/1` recebem configurações por lista de opções. Estas chamadas mostram configurações alternativas no IEx, aberto com `iex -S mix`.

```elixir
Filosofos.executar(filosofos: 6, refeicoes: 2)
ProdutorConsumidor.executar(produtores: 2, consumidores: 3, capacidade: 1, itens_por_produtor: 5)
LeitorEscritor.executar(leitores: 3, escritores: 2, operacoes: 4)
Barbeiro.executar(cadeiras: 1, clientes: 7)
```

## Executar com Docker

O Dockerfile usa a imagem oficial `elixir:1.19.7-otp-27`, compila o projeto durante a construção e executa a demonstração completa por padrão.

```sh
docker info
docker build -t atividade-so-22 .
docker run --rm atividade-so-22
docker run --rm atividade-so-22 mix demonstrar todos
docker run --rm atividade-so-22 mix demonstrar filosofos
docker run --rm atividade-so-22 mix demonstrar produtor-consumidor
docker run --rm atividade-so-22 mix demonstrar leitor-escritor
docker run --rm atividade-so-22 mix demonstrar barbeiro
docker run --rm atividade-so-22 mix test
```

O build, a demonstração completa e os quatro comandos individuais foram validados no Docker Desktop em `linux/amd64`. A execução do ExUnit no contêiner concluiu **15 testes com zero falhas**. Os resultados das demonstrações estão no [relatório](RELATORIO.md).

## Arquivos de estudo

- [Visão geral e equipe](README.md)
- [Enunciado original da atividade](ENUNCIADO.md)
- [Relatório de implementação e declaração de IA](RELATORIO.md)
- [Roteiro de apresentação](APRESENTACAO.md)
- [Gravação das demonstrações](VIDEOS.md)
