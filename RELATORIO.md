# Implementação de problemas clássicos de concorrência em Elixir

- **Instituição** — IFRN, Campus Natal Central
- **Departamento** — DIATINF
- **Curso** — Tecnologia em Análise e Desenvolvimento de Sistemas (TADS)
- **Disciplina** — Sistemas Operacionais · **Professor** — L. A. Minora
- **Semestre** — 2026.2 · **Atividade** — 2.2
- **Equipe** — Fábio Hudson Gomes de Souza, Daniel Araujo Azevedo e Rafael Duarte da Silva de Brito

## Objetivo

O projeto resolve quatro problemas clássicos de concorrência com processos e mensagens em Elixir. Cada implementação controla o acesso ao recurso, respeita sua capacidade e evita espera ocupada. Os testes reproduzem interações em que vários participantes pedem acesso e verificam como as simulações terminam.

## Como os processos se comunicam

Concorrência permite que várias tarefas progridam no mesmo período. Com núcleos disponíveis, elas podem executar no mesmo instante, em paralelo. A BEAM distribui processos leves pelas threads escalonadoras do sistema operacional. Cada processo da BEAM tem PID, estado e caixa de mensagens próprios. As threads de um mesmo processo do sistema operacional compartilham o espaço de endereçamento. [Processos na documentação do Erlang/OTP](https://www.erlang.org/doc/system/ref_man_processes.html)

Um mutex protege uma seção crítica com acesso exclusivo. Um semáforo controla permissões. No projeto, um `GenServer` mantém o estado de cada recurso e trata um pedido por vez. As filas FIFO seguem a ordem em que o servidor recebe os pedidos. Como os participantes executam concorrentemente, essa ordem pode variar entre rodadas. [OSTEP — Semaphores](https://pages.cs.wisc.edu/~remzi/OSTEP/threads-sema.pdf) · [GenServer](https://hexdocs.pm/elixir/GenServer.html) · [Fila do Erlang/OTP](https://www.erlang.org/doc/apps/stdlib/queue.html)

Os participantes executam em `Task` e o barbeiro tem um processo próprio, criado com `spawn_link`. Se um pedido precisa esperar, o coordenador guarda os dados da chamada e retorna `{:noreply, estado}`. Assim, pode tratar outros pedidos e usar `GenServer.reply/2` quando o recurso estiver disponível. Os atrasos representam a duração de uma atividade. O estado e as mensagens determinam quando liberar acesso. [Task](https://hexdocs.pm/elixir/Task.html) · [GenServer](https://hexdocs.pm/elixir/GenServer.html)

## Jantar dos filósofos

Cada filósofo precisa de dois garfos vizinhos. Se todos pegassem um garfo e esperassem pelo outro, o jantar poderia travar em deadlock. O coordenador põe cada pedido na fila e concede os dois garfos juntos quando ambos estão livres. [filosofos.ex](lib/filosofos.ex)

```elixir
garfos = [id, rem(id, estado.quantidade) + 1]
par = MapSet.new(garfos)
MapSet.disjoint?(par, estado.ocupados)
```

O servidor associa o par ao PID do filósofo, e só esse processo pode devolvê-lo. A tarefa come quando recebe os garfos e usa `try ... after` para liberá-los. Quem está na fila espera com as mãos livres, o que elimina o ciclo de espera por uma reserva parcial. A fila impede que pedidos novos ultrapassem os antigos. Isso pode deixar alguns garfos ociosos enquanto o primeiro pedido aguarda um par completo.

Os testes observaram dois pares disjuntos ativos simultaneamente, conferiram as posses e liberações no log e verificaram todas as refeições em mesas de dois, três, cinco e seis filósofos, incluindo uma configuração com zero refeições.

## Produtor e consumidor

O produtor precisa de vaga, e o consumidor precisa de item. O GenServer mantém três filas FIFO, uma para os itens e duas para os pedidos de produção e de consumo. O servidor insere somente com `ocupacao < capacidade` e retira somente com `ocupacao > 0`. Como ele é o único processo que altera a fila de itens, cada retirada entrega um item a um único consumidor. [produtor_consumidor.ex](lib/produtor_consumidor.ex)

```elixir
{{:value, item}, itens} = :queue.out(estado.itens)
ocupacao = estado.ocupacao - 1
GenServer.reply(de, {:ok, item})
```

O buffer fecha depois que os produtores terminam. O fechamento bloqueia novas inserções e mantém os itens disponíveis para retirada. Após a última retirada, os consumidores recebem `:fim`. Se houver fechamento antecipado, os pedidos de inserção pendentes recebem `{:erro, :fechado}`. O buffer fica em memória. Se um consumidor falhar depois de retirar um item, a simulação não tem mecanismo de reentrega.

Os testes verificaram a espera com buffer cheio e vazio, o encerramento após a última retirada e a ordem FIFO. Com três produtores e quatro consumidores, os testes das capacidades 1 e 3 também conferiram o limite do buffer e a integridade dos 30 itens.

## Leitor e escritor

Vários leitores podem consultar o mesmo valor. A escrita exige acesso exclusivo, pois dois escritores poderiam calcular a partir do mesmo valor e perder uma atualização. O servidor mantém os PIDs dos leitores ativos, registra até um escritor e enfileira os pedidos. `atender/1` concede acesso ao escritor na frente da fila quando o recurso fica livre. [leitor_escritor.ex](lib/leitor_escritor.ex)

```elixir
{{:value, {{pid, _} = de, :escrita, id}}, fila} when map_size(estado.leitores) == 0 ->
```

Os leitores que estão juntos na frente da fila recebem cópias do valor. Quando um escritor chega à frente, leitores que chegaram depois esperam o fim da escrita. Só o PID que recebeu o acesso de escrita pode publicar o novo valor. A fila permite que o escritor avance assim que os leitores ativos terminarem.

Um teste manteve dois leitores ativos e verificou a ordem leitor–escritor–leitor–escritor. O outro verificou 30 incrementos sem perda de atualização e 40 leituras consistentes. A demonstração mostra o valor final do contador em memória.

## Barbeiro dorminhoco

O cenário padrão tem um barbeiro, uma cadeira de corte, três cadeiras de espera e sete clientes. Quando o barbeiro está livre, o cliente vai direto ao corte. Durante um corte, quem chega ocupa uma vaga ao fim da fila ou recebe `:lotado` se a sala estiver cheia. [barbeiro.ex](lib/barbeiro.ex)

```elixir
ref = make_ref()
send(estado.barbeiro, {:cortar, id, ref})
```

O barbeiro aguarda em `receive`, executa um corte por vez e envia `{:corte_concluido, self(), ref}` ao terminar. O coordenador confere o PID e a referência para responder `:atendido` ao cliente atual. Depois, chama quem chegou primeiro na fila ou deixa o barbeiro esperar outro cliente.

Os testes seguraram o primeiro corte com uma mensagem, liberaram sete chegadas juntas e verificaram a ocupação das três cadeiras e a ordem dos cortes. Também testaram salas com zero e uma cadeira de espera, o retorno do barbeiro à espera, as confirmações individuais e o encerramento por monitoramento, inclusive durante uma parada antecipada. A duração do corte é simulada. Cortes interrompidos não são registrados para reagendamento.

## Validação

Os testes usam eventos do coordenador, tarefas, confirmações e monitores. Cada caso tem limite de cinco segundos. A suíte cobre os cenários da tabela. As regras de acesso explicam a exclusão mútua e o progresso nas condições indicadas em cada problema.

| Problema | Testes | Principais verificações |
| --- | ---: | --- |
| Jantar dos filósofos | 3 | Pares exclusivos, fila, titularidade, refeições e fim da mesa |
| Produtor e consumidor | 5 | Buffer cheio e vazio, fila, integridade, capacidade e fechamento |
| Leitor e escritor | 2 | Leituras concorrentes, ordem, exclusão mútua e consistência |
| Barbeiro dorminhoco | 5 | Chegadas concorrentes, capacidade, atendimento individual, ordem e encerramento |

No Windows, a validação usou Elixir e Mix 1.19.7 com Erlang/OTP 27.3.4.9. A formatação, a checagem com `mix format --check-formatted` e a compilação com `mix compile --force --warnings-as-errors` passaram. `mix test` registrou **15 testes e zero falhas**. Com `mix test --max-cases 8 --repeat-until-failure 10`, a suíte completou onze rodadas com sementes diferentes.

Na revisão da documentação de 16/12/2026, `mix test` voltou a passar no Windows com 15 testes e zero falhas (semente 77360).

As simulações rodaram juntas três vezes e também individualmente. Nas rodadas completas, cada um dos cinco filósofos terminou três refeições, os consumidores retiraram 12 itens, o contador dos escritores chegou a 6 e a barbearia registrou 4 atendimentos e 3 rejeições.

Com sete chegadas concorrentes e uma cadeira de espera, a simulação registrou dois atendimentos e cinco rejeições. Com três cadeiras, registrou quatro atendimentos e três rejeições. Nas execuções adicionais do buffer com capacidades um e quatro, foram recuperados trinta itens distintos em cada capacidade.

## Docker e limitações gerais

Em 14/12/2026, `docker info` confirmou o Docker 29.9.3 no contexto `desktop-linux`, com Linux x86_64 no WSL2. O Dockerfile usou a base `elixir:1.19.7-otp-27`, compilou com `mix compile --warnings-as-errors` e gerou a imagem `atividade-so-22` para `linux/amd64`. [Imagem oficial do Elixir](https://hub.docker.com/_/elixir)

No contêiner, o comando padrão e os quatro comandos individuais passaram e apresentaram os mesmos totais das rodadas completas com Mix no Windows.

`docker run --rm atividade-so-22 mix test` passou com **15 testes e zero falhas** no contêiner com Elixir 1.19.7 e Erlang/OTP 27 (semente 910678). [Guia da solução](SOLUCAO.md)

A fila FIFO organiza os pedidos que o servidor já recebeu. O progresso depende de os processos ativos receberem tempo de execução e terminarem suas operações. Pedidos pendentes e concessões ficam em memória. Nos filósofos e em leitor e escritor, o processo precisa devolver o recurso. Para recuperar um recurso após o encerramento inesperado de um cliente externo, seria necessário monitorar o cliente e liberar o acesso. Persistência e recuperação de falhas estão fora do escopo das simulações.

## Conclusão

Os quatro problemas usam processos e mensagens com regras próprias para cada recurso. Nos cenários testados, os processos preservaram os limites de acesso e concluíram as simulações.

## Referências

- [Enunciado oficial da atividade 2.2](https://github.com/sistemas-operacionais/2026-2-Bimestre-2-Avaliacao-2)
- [Elixir — GenServer](https://hexdocs.pm/elixir/GenServer.html)
- [Elixir — Task](https://hexdocs.pm/elixir/Task.html)
- [Erlang/OTP — processos](https://www.erlang.org/doc/system/ref_man_processes.html)
- [Erlang/OTP — queue](https://www.erlang.org/doc/apps/stdlib/queue.html)
- [Remzi H. Arpaci-Dusseau e Andrea C. Arpaci-Dusseau — Operating Systems: Three Easy Pieces, capítulo Semaphores](https://pages.cs.wisc.edu/~remzi/OSTEP/threads-sema.pdf)
- [Docker Hub — imagem oficial Elixir](https://hub.docker.com/_/elixir)

## Declaração de uso de inteligência artificial

ChatGPT auxiliou na interpretação dos requisitos, no planejamento e na elaboração das instruções. Codex auxiliou na implementação, na documentação, na execução dos testes e na correção do código. A revisão humana, a reprodução das validações e a preparação da apresentação são responsabilidades da equipe. O professor autorizou o uso de IA conforme a orientação comunicada à turma.
