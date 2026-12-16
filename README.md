# Atividade 2.2 — Concorrência em Elixir

**IFRN — Campus Natal Central · DIATINF · TADS**

**Sistemas Operacionais · Professor L. A. Minora · Semestre 2026.2**

## Equipe

- Fábio Hudson Gomes de Souza
- Daniel Araujo Azevedo
- Rafael Duarte da Silva de Brito

O trabalho implementa quatro problemas clássicos de concorrência. Os participantes executam em processos da BEAM e trocam mensagens com coordenadores `GenServer`, que controlam o acesso a cada recurso.

| Problema | Solução |
| --- | --- |
| Jantar dos filósofos | Uma fila FIFO controla os pedidos. Cada filósofo recebe os dois garfos juntos. |
| Produtor e consumidor | Um buffer FIFO tem capacidade limitada. Produtores aguardam vaga e consumidores aguardam itens. |
| Leitor e escritor | A fila admite grupos de leitores e concede acesso exclusivo a cada escritor. |
| Barbeiro dorminhoco | Um barbeiro atende um cliente por vez. A sala de espera tem vagas limitadas e segue a ordem de chegada. |

## Tecnologias e execução

O projeto usa Elixir 1.19.7, Erlang/OTP 27, Mix, ExUnit e Docker. Execute os comandos na raiz do repositório.

**Com Docker**

```sh
docker build -t atividade-so-22 .
docker run --rm atividade-so-22
docker run --rm atividade-so-22 mix test
```

**Com Mix**

```sh
mix demonstrar
mix test
```

Para rodar um cenário sozinho, acrescente `filosofos`, `produtor-consumidor`, `leitor-escritor` ou `barbeiro` depois de `mix demonstrar`.

A suíte ExUnit passou com **15 testes e zero falhas** tanto com Mix no Windows quanto no contêiner Linux. As quatro demonstrações também foram executadas em conjunto e individualmente no Docker.

## Vídeos de demonstração

Duração total aproximada de **1 minuto e 51 segundos**. [Assistir à playlist no YouTube](https://www.youtube.com/playlist?list=PLC32Ja9Hl1OY)

1. Jantar dos Filósofos.
2. Produtor e Consumidor.
3. Leitor e Escritor.
4. Barbeiro Dorminhoco.
5. Testes Automatizados — ExUnit e Docker.

## Documentação

- [Relatório de implementação e declaração de uso de IA](RELATORIO.md)
- [Guia da solução e comandos por cenário](SOLUCAO.md)
- [Comandos para gravar as demonstrações](VIDEOS.md)
- [Enunciado oficial do professor](https://github.com/sistemas-operacionais/2026-2-Bimestre-2-Avaliacao-2) · [Cópia do enunciado original](ENUNCIADO.md)
