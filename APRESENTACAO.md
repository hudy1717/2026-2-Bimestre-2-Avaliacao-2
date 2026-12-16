# Roteiro de apresentação

**Atividade 2.2 · Sistemas Operacionais · IFRN, Campus Natal Central · TADS 2026.2**

**Equipe** — Fábio Hudson Gomes de Souza (Hudson), Daniel Araujo Azevedo e Rafael Duarte da Silva de Brito.

A equipe sugere **5 a 7 minutos** para a apresentação. Os tempos abaixo incluem trechos dos vídeos e somam cerca de seis minutos. Mostrem os vídeos gravados e expliquem o que aparece no terminal. As falas e perguntas também servem de apoio para uma explicação presencial. [Comandos e pontos para gravar](VIDEOS.md)

## Hudson — Abertura e concorrência em Elixir (55 s)

**Fala sugerida.** “Nosso trabalho tem quatro situações em que várias tarefas disputam recursos. Em Elixir, cada participante roda em um processo da BEAM. Um GenServer recebe os pedidos e decide quando liberar o acesso.”

- **Código.** `Demonstracao.executar/1` seleciona o cenário. `Task.async/1` inicia participantes. Os coordenadores recebem pedidos em `handle_call/3` e podem responder depois com `GenServer.reply/2`.
- **Comando e resultado.** `docker run --rm atividade-so-22` mostra os quatro cenários em sequência, com participantes concorrentes dentro de cada um.
- **Palavras-chave.** Concorrência, BEAM, processo, PID, caixa de mensagens, GenServer.

**Pergunta — Concorrência e paralelismo são a mesma coisa?** Concorrência é ter tarefas em andamento no mesmo período. Paralelismo é executá-las no mesmo instante, por exemplo em núcleos diferentes. A BEAM distribui muitos processos pelas threads escalonadoras.

## Rafael — Jantar dos filósofos (55 s)

**Fala sugerida.** “Cada filósofo precisa de dois garfos, e os vizinhos compartilham um deles. O coordenador só entrega os dois juntos. Enquanto espera, o filósofo fica com as mãos livres. Na gravação, dá para acompanhar o pedido, a refeição e a liberação.”

- **Código.** `Filosofos.pedir_garfos/2` registra o pedido, `atender/1` confere se o par está livre na ordem da fila e `Filosofos.liberar_garfos/1` devolve o par.
- **Comando e resultado.** `docker run --rm atividade-so-22 mix demonstrar filosofos` termina com cinco filósofos e três refeições para cada um.
- **Palavras-chave.** FIFO, par de garfos, exclusão mútua, deadlock.

**Pergunta — Dois filósofos podem comer ao mesmo tempo?** Sim, quando os pares de garfos são disjuntos e os pedidos avançam na fila. Um pedido bloqueado à frente pode adiar pedidos compatíveis.

## Daniel — Produtor e consumidor (55 s)

**Fala sugerida.** “Os produtores colocam itens num buffer de capacidade limitada. Quando está cheio, o produtor espera uma vaga. Quando está vazio, o consumidor espera um item. No fim, o buffer fecha para novas entradas e os consumidores retiram o que sobrou.”

- **Código.** `ProdutorConsumidor.produzir/2` e `consumir/2` fazem os pedidos. `atender/1` libera uma operação quando houver vaga ou item. `fechar/1` sinaliza o fim da produção.
- **Comando e resultado.** `docker run --rm atividade-so-22 mix demonstrar produtor-consumidor` encerra com 12 itens consumidos. Destaque a ocupação e, quando aparecerem, as mensagens de espera.
- **Palavras-chave.** Buffer limitado, FIFO, chamadas pendentes, encerramento.

**Pergunta — Como evitar que dois consumidores retirem o mesmo item?** O GenServer é o único processo que altera a fila. Ele remove cada item antes de conceder a próxima retirada.

## Hudson — Leitor e escritor (55 s)

**Fala sugerida.** “Vários leitores podem consultar o mesmo valor, mas cada escritor precisa acessar o recurso sozinho. Quando um escritor chega à frente da fila, ele aguarda os leitores ativos e os leitores que chegaram depois também esperam.”

- **Código.** `LeitorEscritor.solicitar/3` enfileira pedidos. `atender/1` libera os primeiros leitores em grupo ou um escritor sozinho. `concluir_leitura/1` libera o acesso e `concluir_escrita/2` publica o novo valor.
- **Comando e resultado.** `docker run --rm atividade-so-22 mix demonstrar leitor-escritor` termina com valor 6 após dois escritores fazerem três incrementos cada. Mostre uma leitura com vários leitores ativos e uma escrita com zero leitores ativos.
- **Palavras-chave.** Leitura concorrente, escrita exclusiva, FIFO, starvation.

**Pergunta — Um fluxo de leitores pode deixar um escritor esperando indefinidamente?** Depois que o pedido do escritor entra na fila, novos leitores ficam atrás dele. O progresso depende de os acessos ativos terminarem.

## Rafael — Barbeiro dorminhoco (55 s)

**Fala sugerida.** “Temos um barbeiro, três cadeiras de espera e sete clientes. Quem chega com o barbeiro livre vai direto ao corte. Se ele estiver ocupado, o cliente espera ou vai embora quando a sala está cheia.”

- **Código.** `Barbeiro.chegar/2` registra a chegada. `iniciar_corte/3` associa uma referência ao atendimento e `aguardar_corte/2` envia a confirmação quando o corte termina.
- **Comando e resultado.** `docker run --rm atividade-so-22 mix demonstrar barbeiro` contabiliza sete clientes ao final. Na validação com Docker, quatro foram atendidos e três saíram. A ordem de chegada e a divisão podem variar.
- **Palavras-chave.** Cadeira de corte, fila de espera, FIFO, referência, confirmação.

**Pergunta — Como o coordenador confirma o corte do cliente certo?** Ele guarda a chamada do cliente atual e repassa uma referência única ao barbeiro. Na resposta, confere a referência e o PID do barbeiro antes de confirmar o atendimento.

## Hudson — Docker, testes e conclusão (1 min 10 s)

**Fala sugerida.** “O Docker nos permite rodar o projeto com as versões de Elixir e Erlang descritas no Dockerfile. Neste vídeo o ExUnit mostra 15 testes sem falhas. Eles verificam situações como buffer cheio, leituras simultâneas e fila de espera cheia. Nos quatro problemas, a troca de mensagens organiza o acesso ao recurso.”

- **Código.** O `Dockerfile` compila a aplicação. O Mix chama `Demonstracao.executar/1` nas simulações e executa os casos de `test/` no ExUnit. Os testes usam mensagens e monitores para verificar eventos e encerramentos.
- **Comandos e resultado.** `docker build -t atividade-so-22 .` prepara a imagem. `docker run --rm atividade-so-22 mix test` encerra com `15 tests, 0 failures`.
- **Palavras-chave.** Docker, Mix, ExUnit, sincronização, encerramento.

**Pergunta — Os testes garantem o funcionamento em qualquer situação?** Eles verificam os cenários executados. As regras de acesso explicam a exclusão mútua, e o progresso pressupõe processos ativos que terminem suas operações. [Detalhes e limitações no relatório](RELATORIO.md)
