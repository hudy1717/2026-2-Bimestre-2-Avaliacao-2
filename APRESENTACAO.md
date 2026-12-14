# Roteiro de apresentação

**IFRN — Campus Natal Central · DIATINF · TADS · Sistemas Operacionais 2026.2**

**Professor** — L. A. Minora · **Estudante** — Fábio Hudson Gomes de Souza

## Abertura — 1 minuto

“Este projeto implementa quatro problemas de sincronização em Elixir. Em todos eles, os participantes executam em processos da BEAM. Cada coordenador decide quando conceder acesso a um recurso, utilizando o próprio estado e as mensagens que recebe.”

Use um exemplo de cada problema para identificar o recurso disputado e a regra de acesso. A demonstração completa é uma sequência de quatro cenários. Em cada cenário, as atividades dos participantes se sobrepõem no tempo.

## Vocabulário para a apresentação

| Conceito | Como explicar |
| --- | --- |
| Concorrência | Várias tarefas estão em andamento no mesmo período. Uma CPU pode alternar entre elas. |
| Paralelismo | Operações executam no mesmo instante, por exemplo em núcleos distintos. |
| Thread do sistema operacional | Fluxo de execução agendado pelo sistema, com pilha e estado de execução próprios. Threads de um processo compartilham seu espaço de endereçamento. |
| Processo Elixir | Unidade leve de execução da BEAM, com PID, memória lógica própria e caixa de mensagens. O runtime distribui muitos processos por threads escalonadoras. |
| BEAM | Máquina virtual que executa código Erlang e Elixir, agenda processos e entrega sinais e mensagens. |
| Mailbox | Caixa de mensagens de um processo. `send(pid, mensagem)` envia e `receive` aguarda um padrão compatível. |
| GenServer | Comportamento OTP para implementar um servidor com estado. O servidor atende mensagens em callbacks, como `handle_call/3`. Pode responder à chamada depois com `GenServer.reply/2`. |
| Seção crítica | Região em que acessos concorrentes a um recurso precisam obedecer a regras, como a atualização do contador por um escritor. |
| Mutex | Primitiva que permite a um participante por vez entrar numa seção crítica. |
| Semáforo | Primitiva com contador de permissões. Quando não há permissões, quem pede pode bloquear até que uma seja devolvida. |
| Condição de corrida | O resultado depende de uma intercalação não coordenada, como dois escritores que leem 0 e depois gravam 1. |
| Deadlock | Um conjunto fica impedido de progredir porque seus participantes esperam uns pelos outros. |
| Starvation | Um participante permanece esperando enquanto outros conseguem avançar. Uma fila sem ultrapassagem reduz esse risco quando os participantes ativos terminam suas operações. |

## Demonstrações — cerca de 1 minuto por problema

### Jantar dos filósofos

Execute `mix demonstrar filosofos`. Mostre os cinco filósofos, cada um com três refeições, e destaque um pedido seguido de concessão e liberação. Filósofos vizinhos compartilham um garfo. Filósofos com pares disjuntos podem comer ao mesmo tempo.

Em [filosofos.ex](lib/filosofos.ex), `pedir_garfos/2` entra na fila e `atender/1` testa `MapSet.disjoint?` para conceder o par inteiro. Quem está esperando fica sem garfos. Com isso, desaparece a situação em que cada filósofo retém um garfo à espera do outro. A fila é FIFO e o primeiro pedido pode adiar pedidos compatíveis que estão atrás dele.

### Produtor e consumidor

Execute `mix demonstrar produtor-consumidor`. Observe as linhas `Buffer vazio`, `Buffer cheio` e a ocupação. Se uma linha de espera não aparecer em uma rodada, use os testes de buffer cheio e vazio para reproduzir essa condição.

Em [produtor_consumidor.ex](lib/produtor_consumidor.ex), o coordenador guarda filas para itens, produtores e consumidores. `handle_call/3` coloca a chamada na fila e `atender/1` responde assim que houver vaga ou item. O processo principal espera os produtores e fecha o buffer. Os consumidores ainda retiram os itens que restam e recebem `:fim` quando a fila esvazia.

### Leitor e escritor

Execute `mix demonstrar leitor-escritor`. Mostre duas leituras com leitores ativos simultâneos, uma escrita com zero leitores e o valor final 6, que corresponde a dois escritores fazendo três incrementos cada.

Em [leitor_escritor.ex](lib/leitor_escritor.ex), `atender/1` libera toda a sequência de leitores na frente da fila. Ao encontrar um escritor, espera os leitores ativos terminarem. A escrita seguinte só é concedida quando o coordenador não tem leitor nem outro escritor ativo. Só o PID com a concessão pode publicar o novo valor.

### Barbeiro dorminhoco

Execute `mix demonstrar barbeiro`. Mostre a espera inicial, o primeiro cliente indo à cadeira de corte, a ocupação das três cadeiras da sala, uma possível rejeição e o retorno do barbeiro à espera. A soma de atendidos e rejeitados deve ser sete.

Em [barbeiro.ex](lib/barbeiro.ex), `iniciar_corte/3` cria `make_ref()` e envia `{:cortar, id, ref}` ao processo do barbeiro. O barbeiro executa o corte e devolve a referência. O coordenador confirma `:atendido` à chamada daquele cliente e só então chama o próximo da fila. O cliente aguarda a resposta do seu pedido durante o corte.

## Perguntas prováveis

### Como demonstrar concorrência sem depender de atrasos?

Os testes recebem sinais de que os pedidos chegaram e controlam o ponto em que o participante termina. O teste de leitura mantém duas tarefas com acesso ao mesmo tempo. O teste da barbearia retém o corte atual e observa a fila lotar.

### Por que o GenServer libera respostas mais tarde?

Quando faltam garfos, espaço, itens ou acesso ao recurso, a chamada permanece pendente. O coordenador segue tratando mensagens e responde a ela quando o estado permite. Os processos em espera não consultam repetidamente o estado.

### Onde existe exclusão mútua?

O GenServer modifica seu estado em um callback por vez. A política de acesso também assegura exclusividade para cada garfo, para o escritor e para a cadeira de corte. O buffer é atualizado exclusivamente pelo coordenador.

### Por que usar FIFO?

Pedidos já registrados pelo coordenador não são ultrapassados. Nos filósofos, isso pode manter ociosos garfos compatíveis com pedidos posteriores por algum tempo. Em leitor e escritor, isso impede que novos leitores passem à frente de um escritor que já espera.

### Como se sabe que cada cliente recebeu a confirmação certa?

Cada chamada tem uma referência de resposta do GenServer. O coordenador guarda a chamada do cliente atual e associa o corte a uma referência própria. Ao receber a mensagem do barbeiro com a referência esperada, responde à chamada guardada.

### O que distingue a cadeira de corte das cadeiras de espera?

O campo `atual` representa a cadeira de corte. A fila guarda apenas quem ainda espera. Com zero cadeiras na fila, um cliente ainda pode ser atendido quando o barbeiro está ocioso.

### Se os testes passaram, o programa está livre de travamentos em qualquer situação?

Os testes verificam as interações dos cenários executados e têm limites de tempo. A justificativa de progresso considera execução normal, com processos escalonados e operações que terminam. Interrupções inesperadas e mudanças na API exigiriam tratamento adicional.

### Por que Docker?

O Dockerfile descreve um ambiente reproduzível com Elixir e OTP compatíveis. No Docker Desktop, a imagem executou os quatro problemas em conjunto e individualmente. A suíte ExUnit também foi executada no contêiner e passou com 15 testes e zero falhas.

## Fechamento

Para mostrar todos os problemas, execute `mix demonstrar`. Para verificar os cenários automatizados, execute `mix test`. O [guia da solução](SOLUCAO.md) inclui os comandos Docker e exemplos de configuração. No PowerShell, os mesmos comandos Mix aceitam `mix.bat` no lugar de `mix`.
