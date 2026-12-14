# Implementação de problemas clássicos de concorrência em Elixir

- **Instituição** — IFRN, Campus Natal Central
- **Departamento** — DIATINF
- **Curso** — Tecnologia em Análise e Desenvolvimento de Sistemas (TADS)
- **Disciplina** — Sistemas Operacionais · **Professor** — L. A. Minora
- **Semestre** — 2026.2 · **Atividade** — 2.2
- **Estudante** — Fábio Hudson Gomes de Souza

A composição da equipe atual está pendente de confirmação. A identificação acima registra o estudante associado a esta entrega.

## Introdução e objetivos

Os quatro problemas da atividade representam disputas por recursos de capacidades diferentes. No jantar, cada filósofo depende de um par de garfos. No buffer, é preciso controlar vagas e itens. No recurso compartilhado, leituras podem se sobrepor e escritas exigem acesso exclusivo. Na barbearia, uma cadeira de corte serve a uma fila de espera limitada.

O objetivo geral é implementar essas regras com processos e troca de mensagens em Elixir. Os objetivos específicos são preservar os limites de cada recurso, evitar espera ocupada, justificar o progresso em execução normal, concluir cada simulação e reproduzir as interações relevantes com testes automatizados.

## Fundamentação e estratégia de sincronização

Concorrência ocorre quando várias atividades estão em andamento no mesmo período. Paralelismo ocorre quando operações executam no mesmo instante. A BEAM usa threads escalonadoras do sistema operacional para executar muitos processos leves de Erlang ou Elixir. Quando há núcleos disponíveis, esses escalonadores podem executar processos em paralelo. Os processos BEAM têm PID, estado e mailbox próprios. Threads de um mesmo processo nativo compartilham seu espaço de endereçamento, embora tenham pilhas e estados de execução individuais. [Processos na documentação do Erlang/OTP](https://www.erlang.org/doc/system/ref_man_processes.html)

O mutex concede acesso exclusivo a uma seção crítica. Um semáforo administra um número de permissões, permitindo bloquear quem pede quando todas estão ocupadas. Neste projeto, a exclusão e a concessão de acesso são implementadas pela propriedade do estado e pela ordem em que um `GenServer` atende suas mensagens. Uma fila FIFO mantém a ordem em que o coordenador registra os pedidos. Mensagens enviadas por processos distintos podem chegar em ordens diferentes entre execuções. [OSTEP — Semaphores](https://pages.cs.wisc.edu/~remzi/OSTEP/threads-sema.pdf) · [GenServer](https://hexdocs.pm/elixir/GenServer.html) · [Fila do Erlang/OTP](https://www.erlang.org/doc/apps/stdlib/queue.html)

Cada participante das simulações roda em uma `Task` ou, no caso do barbeiro, em um processo criado com `spawn_link`. Quando o acesso fica pendente, o coordenador conserva os dados da chamada e retorna `{:noreply, estado}`. Depois, usa `GenServer.reply/2` para responder à chamada específica. O processo que chamou espera a resposta enquanto o servidor segue livre para tratar chegadas, liberações e encerramentos. Os atrasos das demonstrações apenas dão duração às atividades simuladas. As decisões de acesso dependem do estado e das mensagens. [Task](https://hexdocs.pm/elixir/Task.html) · [GenServer](https://hexdocs.pm/elixir/GenServer.html)

## Jantar dos filósofos

Cada filósofo precisa de dois garfos adjacentes no anel. O risco de deadlock aparece quando cada participante retém um garfo e aguarda o outro. Em [filosofos.ex](lib/filosofos.ex), o coordenador calcula o par, insere a chamada em uma fila e concede ambos os garfos quando o par é disjunto do conjunto ocupado.

```elixir
garfos = [id, rem(id, estado.quantidade) + 1]
par = MapSet.new(garfos)
MapSet.disjoint?(par, estado.ocupados)
```

A cada concessão, o mesmo callback associa os dois garfos ao PID titular, atualiza o conjunto de ocupados e libera a chamada. A tarefa só come depois de receber o par. Ao terminar, libera os garfos com `try ... after`. Uma chamada de outro PID não solta o par. Como quem está na fila não reserva garfos, não existe ciclo de retenção parcial. A fila impede ultrapassagens e o primeiro pedido pode progredir quando os detentores atuais terminam. Essa escolha pode deixar garfos ociosos enquanto o pedido na frente da fila está bloqueado.

Os testes observaram dois pares disjuntos ativos simultaneamente, conferiram as posses e liberações no log e verificaram todas as refeições em mesas de dois, três, cinco e seis filósofos, incluindo uma configuração com zero refeições.

## Produtor e consumidor

O produtor precisa de vaga e o consumidor precisa de item. Se dois participantes atualizassem a mesma fila sem coordenação, poderiam retirar o mesmo item, perder itens ou ultrapassar o limite. Em [produtor_consumidor.ex](lib/produtor_consumidor.ex), o GenServer possui três filas FIFO para itens, chamadas de produção e chamadas de consumo. Uma inserção só ocorre com `ocupacao < capacidade`. Uma retirada só ocorre com `ocupacao > 0`. O coordenador move um item por vez e confirma cada operação à chamada correspondente.

```elixir
{{:value, item}, itens} = :queue.out(estado.itens)
ocupacao = estado.ocupacao - 1
GenServer.reply(de, {:ok, item})
```

O encerramento normal espera todos os produtores e fecha o buffer. O fechamento impede novas inserções e permite retirar as já confirmadas. Após a última retirada, os consumidores recebem `:fim`. Se alguém pedir fechamento antecipado, as inserções pendentes recebem `{:erro, :fechado}`. Os itens e as chamadas residem em memória. Uma falha de processo após a retirada pode impedir o trabalho posterior sobre o item. A simulação não reentrega itens retirados.

Os testes observaram o bloqueio com buffer cheio e vazio, verificaram o encerramento com fila drenada e conferiram a ordem FIFO, os limites e a integridade de trinta itens com três produtores e quatro consumidores nas capacidades um e três.

## Leitor e escritor

Os leitores podem usar o valor simultaneamente. Atualizações concorrentes por escritores poderiam sobrescrever resultados, e permitir a entrada irrestrita de leitores poderia manter escritores esperando. Em [leitor_escritor.ex](lib/leitor_escritor.ex), o servidor registra leitores ativos por PID, registra até um escritor e enfileira todos os pedidos. A cláusula de escrita em `atender/1` só admite um escritor da frente da fila quando não há leitores.

```elixir
{{:value, {{pid, _} = de, :escrita, id}}, fila} when map_size(estado.leitores) == 0 ->
```

Leitores consecutivos na frente da fila recebem cópias do valor de leitura. Quando um escritor chega à cabeça, os leitores posteriores esperam. O escritor calcula a atualização enquanto detém a concessão e o coordenador aceita a publicação apenas do PID autorizado. Sob operações finitas e escalonamento normal, os pedidos anteriores liberam o caminho sem que pedidos novos possam tomar seu lugar.

O teste controlado manteve dois leitores ativos e verificou a ordem leitor–escritor–leitor–escritor nas concessões pendentes. O segundo teste observou trinta incrementos sem perda de atualização e quarenta leituras consistentes. A demonstração usa um contador em memória para tornar o resultado inspecionável.

## Barbeiro dorminhoco

O cenário padrão tem um barbeiro, três cadeiras de espera e sete clientes. A cadeira de corte é controlada separadamente. O coordenador em [barbeiro.ex](lib/barbeiro.ex) encaminha o primeiro cliente diretamente ao corte quando a cadeira está livre. Com corte em andamento, o cliente entra no fim da fila se houver vaga. Se todas as cadeiras da fila estiverem ocupadas, recebe `:lotado`.

```elixir
ref = make_ref()
send(estado.barbeiro, {:cortar, id, ref})
```

O processo do barbeiro aguarda em `receive`. Ele executa um corte por vez e envia `{:corte_concluido, self(), ref}` assim que termina. O coordenador confere o PID e a referência para responder `:atendido` à chamada do cliente atual. A seguir, retira o cliente mais antigo da fila ou deixa o barbeiro aguardar um novo cliente. A ordem FIFO considera as chegadas recebidas pelo coordenador.

Os testes seguraram o primeiro corte por mensagem, liberaram sete chegadas juntas, verificaram três vagas ocupadas e compararam a ordem de admissão com a de corte. Também verificaram zero e uma cadeira de espera, o retorno à espera, as confirmações individuais e o encerramento do barbeiro por monitoramento, inclusive durante uma parada antecipada. O modelo usa duração simulada e dispensa persistência ou reagendamento de cortes interrompidos.

## Validação

Os testes usam eventos do coordenador, tarefas, mensagens de confirmação e monitores. Cada caso tem limite de cinco segundos. A suíte valida as condições exercitadas. As garantias de exclusão e de progresso em execução normal decorrem das regras de concessão descritas em cada problema.

| Problema | Testes | Principais verificações |
| --- | ---: | --- |
| Jantar dos filósofos | 3 | Pares exclusivos, fila, titularidade, refeições e fim da mesa |
| Produtor e consumidor | 5 | Buffer cheio e vazio, fila, integridade, capacidade e fechamento |
| Leitor e escritor | 2 | Leituras concorrentes, ordem, exclusão mútua e consistência |
| Barbeiro dorminhoco | 5 | Chegadas concorrentes, capacidade, atendimento individual, ordem e encerramento |

A validação usou Elixir e Mix 1.19.7 com Erlang/OTP 27.3.4.9 no Windows. `mix format`, `mix format --check-formatted` e `mix compile --force --warnings-as-errors` foram concluídos com sucesso. `mix test` passou com **15 testes e zero falhas**. O comando `mix test --max-cases 8 --repeat-until-failure 10` também passou em onze rodadas com sementes diferentes.

`mix demonstrar` foi executado três vezes e cada problema também foi executado individualmente. Nas rodadas completas, os cinco filósofos concluíram três refeições cada, foram consumidos doze itens, o contador dos escritores terminou em seis e a barbearia registrou quatro atendimentos e três rejeições.

Com sete chegadas concorrentes e uma cadeira de espera, a simulação registrou dois atendimentos e cinco rejeições. Com três cadeiras, registrou quatro atendimentos e três rejeições. Nas execuções adicionais do buffer com capacidades um e quatro, foram recuperados trinta itens distintos em cada capacidade.

## Docker e limitações gerais

Em 14/12/2026, após a reativação do Hyper-V, `docker info` confirmou o motor Docker 29.9.3 em execução no contexto `desktop-linux`, com Linux x86_64 no WSL2. O Dockerfile construiu a imagem `atividade-so-22` para `linux/amd64` com a base oficial `elixir:1.19.7-otp-27`. A compilação com `mix compile --warnings-as-errors` passou durante o build. [Imagem oficial do Elixir](https://hub.docker.com/_/elixir)

O comando padrão da imagem e os quatro comandos individuais terminaram com sucesso. Em ambas as modalidades, os cinco filósofos completaram três refeições cada, o buffer entregou 12 itens, os escritores chegaram ao valor final 6 e a barbearia registrou 4 atendimentos e 3 rejeições.

`docker run --rm atividade-so-22 mix test` executou a suíte ExUnit completa no contêiner com Elixir 1.19.7 e Erlang/OTP 27. O resultado foi de **15 testes e zero falhas** (semente 910678). Os comandos constam no [guia da solução](SOLUCAO.md).

Fila FIFO disciplina os pedidos que já chegaram. A garantia de progresso pressupõe que os processos ativos sejam escalonados e terminem suas operações. Chamadas pendentes e concessões são mantidas em memória. Os módulos dos filósofos e de leitores e escritores pressupõem que o titular libere o recurso no protocolo de execução. Um encerramento anormal de um cliente externo após a concessão exigiria monitoramento e recuperação próprios. As simulações não substituem um protocolo durável ou tolerante a falhas.

## Conclusão

Os quatro cenários usam a mesma base de processos e mensagens, com políticas de concessão diferentes para cada recurso. A reserva atômica de garfos, a fila limitada de itens, a admissão de leitores em grupo e a confirmação individual de cortes mantiveram as regras previstas nos cenários testados.

## Referências

- [Enunciado oficial da atividade 2.2](https://github.com/sistemas-operacionais/2026-2-Bimestre-2-Avaliacao-2)
- [Elixir — GenServer](https://hexdocs.pm/elixir/GenServer.html)
- [Elixir — Task](https://hexdocs.pm/elixir/Task.html)
- [Erlang/OTP — processos](https://www.erlang.org/doc/system/ref_man_processes.html)
- [Erlang/OTP — queue](https://www.erlang.org/doc/apps/stdlib/queue.html)
- [Remzi H. Arpaci-Dusseau e Andrea C. Arpaci-Dusseau — Operating Systems: Three Easy Pieces, capítulo Semaphores](https://pages.cs.wisc.edu/~remzi/OSTEP/threads-sema.pdf)
- [Docker Hub — imagem oficial Elixir](https://hub.docker.com/_/elixir)

## Declaração de uso de inteligência artificial

ChatGPT foi utilizado para auxiliar na interpretação dos requisitos, no planejamento e na elaboração das instruções. Codex auxiliou na implementação, na documentação, na execução dos testes e na correção do código. A revisão humana, a reprodução das validações e a preparação para a apresentação ficam a cargo do estudante. Essas etapas permanecem pendentes. O uso de IA foi autorizado pelo professor, conforme a orientação comunicada à turma.
