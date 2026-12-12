![Logo UERN][image1]

**UNIVERSIDADE DO ESTADO DO RIO GRANDE DO NORTE**

**Curso de Ciência da Computação \- FANAT \- DI**

**Compiladores e Paradigmas de programação**

**Transpilador de Elixir para Ruby**

**Discentes:**

**Alex Cristhian Lima de Medeiros**

**Felipe Rezes de Moura**

**Gabriel Henrique Oliveira Jales Ramalho**

**Rennan Cristian Machado Felix**

**Mossoró/RN \- 2026**

**Sumário:**

**[1 Introdução	3](#bookmark=id.hqyszekrdobk)**

[1.1 Contexto e Objetivo	3](#bookmark=id.vb8hoqal8m7f)

[1.2 Linguagens de Origem e Destino	3](#bookmark=id.wi2eghf8f56)

[1.3 Justificativa — Por que Transpilar Elixir para Ruby?	3](#bookmark=id.n2lrubg2392r)

[1.4 Metodologia	3](#bookmark=id.qrd3erpmhc60)

[1.5 Organização do Documento	4](#bookmark=id.pke31n2yf6sn)

[**2 Fundamentação Teórica	4**](#bookmark=id.dy43upbu0im4)

[2.1 Conceitos de Transpilação	4](#bookmark=id.sf9xuj18vcrs)

[2.2 Diferenças Semânticas: Elixir vs Ruby	4](#bookmark=id.l3a5xbx6u3ro)

[2.3 Abordagens das Fases de Análise	4](#bookmark=id.pg8075y7n0jl)

[2.4 Geração de Código	5](#bookmark=id.ny9yr5xcud1z)

[**3 Arquitetura da Solução	5**](#bookmark=id.u3ypgy47wfs)

[3.1 Visão Geral dos Módulos	5](#bookmark=id.336xt83eeqnw)

[3.2 Pipeline de Transpilação	5](#bookmark=id.tbrybimiwhz3)

[3.3 Representação Intermediária (AST)	5](#bookmark=id.srtlp1dvzcm8)

[3.4 Gerenciamento de Estado na Análise Semântica	6](#bookmark=id.dkm3tyq6aqyb)

[**4 Implementação dos Construtos da Linguagem	6**](#bookmark=id.wkb7x59cfhx6)

[4.1 Variáveis e Atribuição	6](#bookmark=id.94kp1e3hdomv)

[4.2 Entrada e Saída Padrão	6](#bookmark=id.smimx1ntqpnb)

[4.3 Expressões Aritméticas	7](#bookmark=id.r7cpw42fmt5g)

[4.4 Expressões Lógicas	7](#bookmark=id.lk8mmg4pwmcu)

[4.5 Estruturas Condicionais	7](#bookmark=id.nqiit6f8jm8o)

[4.6 Estruturas de Repetição	7](#bookmark=id.6o98jljulxmd)

[4.7 Funções	7](#bookmark=id.oz346i6faewh)

[4.8 Módulos e Aliases	8](#bookmark=id.h9m9bvgyl8ol)

[4.9 Tratamento de Exceções	8](#bookmark=id.ug0fdpy27fit)

[4.10 Estruturas de Dados	8](#bookmark=id.1urt9ekjnsj)

[4.11 Interop Erlang/OTP	8](#bookmark=id.s7bdpw1gc8je)

[**5 Mapeamentos Específicos (Elixir → Ruby)	8**](#bookmark=id.r00yzlmtth1p)

[5.1 Kernel / Funções Built-in	8](#bookmark=id.e8oqxvif8ul5)

[5.2 Exemplos Práticos de Transpilação (Antes e Depois)	9](#bookmark=id.1ffd58yydq2c)

[5.3 Enum / Stream	9](#bookmark=id.fs8jkwdkahee)

[5.4 Map / MapSet	9](#bookmark=id.gxu7y1rqsc7)

[5.5 Float / Integer / String	9](#bookmark=id.iyc77v28w6hw)

[5.6 Task / Process	9](#bookmark=id.r00yzlmtth1p)

[**6 Análise Semântica e Validações	9**](#bookmark=id.z0as2qizfg8r)

[6.1 Inferência de Variáveis e Escopo	9](#bookmark=id.7nn3fqj1h1t3)

[6.2 Detecção de Variáveis Não Utilizadas	9](#bookmark=id.86z0u7m3vkmg)

[6.3 Validação de Alvos de Atribuição	9](#bookmark=id.jytv83ftttkm)

[6.4 Agrupamento de Cláusulas de Função	9](#bookmark=id.t26k85i5yuly)

[**7 Testes e Validação	10**](#bookmark=id.1x2vb3iz0hdf)

[7.1 Suite de Testes Automatizados	10](#bookmark=id.2c4e8ad3glax)

[7.2 Exemplos de Validação (13 programas)	10](#bookmark=id.wc5locp5trsc)

[7.3 Cobertura de Construtos Obrigatórios	11](#bookmark=id.tbbct0wqe42b)

[**8 Limitações e Trabalhos Futuros	11**](#bookmark=id.9rlju7ncd27p)

[8.1 Recursos Não Implementados	11](#bookmark=id.ws9oywbksvq1)

[8.2 Issues Conhecidos	12](#bookmark=id.t5v50emp7zjm)

[8.3 Sugestões de Evolução	12](#bookmark=id.9eu0mv6dxf47)

[**9 Conclusão	12**](#bookmark=id.esoxhutctvey)

[9.1 Resumo das Conquistas	12](#bookmark=id.jqkh969ofr93)

[9.2 Lições Aprendidas	12](#bookmark=id.g2rta6log7ul)

[9.3 Considerações Finais	13](#bookmark=id.7neu95iojmg2)

**10 Referências	13**

[**11 Apêndices	13**](#bookmark=id.cu3anbiyczru)

[A. Gramática (Resumo)	13](#bookmark=id.3oi4eg2nr4gt)

[B. AST — Principais Nós	14](#bookmark=id.3ntrcj6a5pum)

[C. Como Executar / Comandos	14](#bookmark=id.lhr0kyj3h9ek)

[D. Código-Fonte dos Exemplos	14](#bookmark=id.pu8du8w55nmq)

# 

**1\. Introdução**

**1.1 Contexto e Objetivo**

Este relatório documenta o desenvolvimento de um transpilador de código-fonte Elixir para Ruby, capaz de converter programas escritos em um subconjunto significativo da linguagem Elixir para código Ruby funcional e idiomático. O projeto nasce da necessidade acadêmica de demonstrar domínio sobre as fases clássicas de compilação — análise léxica, sintática, semântica e geração de código — aplicadas a linguagens modernas, de alto nível e com paradigmas funcionais.

**1.2 Linguagens de Origem e Destino**

A **linguagem de origem** é o Elixir (versão 1.15+), especificamente um subconjunto que abrange variáveis com pattern matching, funções nomeadas e anônimas, módulos, estruturas de controle (condicionais, repetições, exceções), coleções (listas, tuplas, mapas, MapSet), comprehensions, captures e interoperação básica com Erlang/OTP (:timer, :ets, :math, :erlang).  
A **linguagem de destino** é o Ruby 3.4+, escolhido por sua sintaxe expressiva, tipagem dinâmica, closures nativas (blocos, procs, lambdas) e suporte a pattern matching experimental (case/in) e pin operator (^), recursos que permitem mapear grande parte das construções Elixir de forma direta e legível.

**1.3 Justificativa — Por que Transpilar Elixir para Ruby?**

A proximidade histórica e filosófica entre Elixir e Ruby torna este exercício especialmente relevante. José Valim, criador do Elixir, foi desenvolvedor Ruby proeminente — membro do Rails Core Team, autor de gems amplamente utilizadas como Devise e Simple Form. Ele criou o Elixir justamente porque o Ruby não oferecia o que ele precisava: concorrência real via lightweight processes, tolerância a falhas via supervision trees, imutabilidade por padrão e a robustez da VM BEAM (herdada do Erlang/OTP).  
Valim amava a expressividade do Ruby, mas esbarrava nas limitações do Global VM Lock (GVL) e na ausência de processos supervisionados. Em vez de abandonar o ecossistema, ele criou uma linguagem com "alma Ruby" rodando sobre a BEAM. Este transpilador inverte o fluxo: leva código Elixir de volta para Ruby, demonstrando que, apesar das diferenças de runtime, a superfície sintática e semântica compartilha DNA comum. É um exercício de interoperabilidade conceitual — útil para migração gradual, prototipagem, ensino de compiladores e compreensão das trade-offs entre actor model (Elixir) e threaded OO (Ruby).

**1.4 Metodologia**

O desenvolvimento seguiu abordagem incremental por fases de compilador: primeiro o lexer, depois o parser, então a análise semântica e por fim o codegen. Cada fase foi validada com testes unitários isolados antes da integração. Os 13 programas em exemplos-origem/ não guiaram o desenvolvimento — serviram apenas como validação final e regressão, expondo lacunas que foram corretas nas últimas iterações.  

**Pré-requisitos:** Elixir 1.14+ / Erlang/OTP 25+ e Ruby 3.0+ instalados e no `PATH`.

**Instalação (oficial):**

*Elixir + Erlang/OTP:*
- **Windows:** Baixe o instalador em https://elixir-lang.org/install.html#windows (inclui Erlang/OTP) ou use `choco install elixir` / `scoop install elixir`
- **macOS:** `brew install elixir` (instala Erlang automaticamente)
- **Linux (Ubuntu/Debian):** 
  ```bash
  # Via repositório Erlang Solutions (recomendado para versão atual)
  wget https://packages.erlang-solutions.com/erlang-solutions_2.0_all.deb && sudo dpkg -i erlang-solutions_2.0_all.deb
  sudo apt-get update && sudo apt-get install esl-erlang elixir
  ```
- **Docker:** `docker run -it --rm elixir:1.15` (imagem oficial)

*Ruby 3.0+:*
- **Windows:** RubyInstaller em https://rubyinstaller.org/downloads/ (versão "with Devkit" recomendada)
- **macOS:** `brew install ruby` (ou use rbenv/rvm para múltiplas versões)
- **Linux:** `sudo apt-get install ruby-full` (Ubuntu/Debian) ou use rbenv/rvm
- **Docker:** `docker run -it --rm ruby:3.2`

*Verificar instalação:*
```bash
elixir --version    # Elixir 1.14+, OTP 25+
ruby --version      # Ruby 3.0+
```

**Compilar e testar:**
```bash
mix compile
mix test            # 72/73 passam (1 falha esperada: teste que aguardava 'for' não suportado)
```

**Transpilar e executar:**
```bash
mix transpilar exemplos-origem/07_mdc.exs
ruby exemplos-origem/07_mdc.rb
```

**1.5 Organização do Documento**

Este relatório segue a estrutura clássica de compiladores: fundamentação teórica, arquitetura da solução, implementação dos construtos por categoria, mapeamentos específicos, análise semântica, testes e validação, limitações e conclusão.

**2\. Fundamentação Teórica**

**2.1 Conceitos de Transpilação**

Transpilação (source-to-source compilation) converte código entre linguagens de mesmo nível de abstração, preservando a estrutura algorítmica. Diferente de compilação para bytecode ou código de máquina, o artefato final é código-fonte legível na linguagem alvo, o que exige mapeamentos semânticos cuidadosos — não basta traduzir sintaxe, é preciso preservar comportamento.

**2.2 Diferenças Semânticas: Elixir vs Ruby**

Elixir é uma linguagem funcional, imutável por padrão, com concorrência baseada no modelo de atores (processos leves isolados, comunicação por passagem de mensagens) rodando sobre a BEAM. Ruby é multi-paradigma, orientado a objetos, mutável, com threads nativas limitadas pelo GVL. Em Elixir, funções são cidadãs de primeira classe com aridade múltipla e pattern matching nos parâmetros; em Ruby, closures existem como blocos, procs e lambdas, mas sempre com aridade única e sem pattern matching nativo nos argumentos. Exceções em Elixir são valores que podem ser casados em rescue; em Ruby, raise/rescue é o único mecanismo. Módulos Elixir são namespaces de funções; módulos Ruby são mixins para classes. Estas diferenças ditam cada decisão de mapeamento no codegen.

**2.3 Abordagens das Fases de Análise**

A **análise léxica** foi implementada com lexer escrito à mão (hand-written) usando expressões regulares, retornando tokens tipados (%Token{type, lexeme, line, col}). Optou-se por não usar geradores (como leex) para manter controle total sobre mensagens de erro com posição exata (linha/coluna) e facilitar a adição de tokens específicos como ~s sigils, ^ pin, <- left arrow e & capture.  
A **análise sintática** utiliza recursive descent com precedência de operadores (estilo Pratt simplificado). A escolha por parser manual, em vez de yecc/parser generator, deu flexibilidade para tratar construções não-LL(1) como fn sem parênteses, def com guards inline, with com múltiplas cláusulas e a ambiguidade entre chamada de função e tupla. A precedência é codificada em tabela (módulo Ast.precedencia/0), permitindo expressões binárias aninhadas sem recursão infinita.  
A **análise semântica** roda em single-pass com environment (MapSet de variáveis ligadas). A decisão por single-pass, em vez de múltiplas passagens, simplifica a arquitetura e atende ao escopo: inferência de escopo léxico, detecção de variáveis não utilizadas (warning), validação de alvos de atribuição (rejeita 1 = x), e agrupamento de cláusulas de função por nome para decidir visibilidade (público se qualquer cláusula é def, privado só se todas são defp). O ambiente é passado implicitamente e atualizado a cada binding de pattern — case, fn, with, atribuição destruturing e parâmetros de função.

**2.4 Geração de Código**

O codegen segue o padrão Visitor sobre a AST, gerando strings Ruby com indentação controlada. A estratégia é mapeamento direto nó-a-nó: expressões viram expressões Ruby equivalentes, statements viram statements, blocos viram blocos. Capturas & viram lambdas ->(args){...} com placeholders p1, p2...; case/cond viram case in/elsif encadeados; módulos viram module ... end aninhados. Uma tabela de mapeamentos (chamada_modulo/4, chamada_erlang/4) trata chamadas de biblioteca padrão (Kernel, Enum, Map, Float, Integer, String, Task) e módulos Erlang (:timer, :math, :ets, :erlang), convertendo para equivalentes Ruby idiomáticos (ex.: Enum.map → .map, :math.sqrt → Math.sqrt, :ets → Hash global). O codegen evita geração de código que exigiria runtime customizado — tudo deve rodar em Ruby padrão.

**3\. Arquitetura da Solução**

**3.1 Visão Geral dos Módulos**

O transpilador organiza-se em quatro módulos principais, cada um responsável por uma fase do pipeline, mais a tarefa Mix de linha de comando:  
lib/transpilador/lexer.ex — análise léxica, entrada: string Elixir, saída: lista de %Token{}  
lib/transpilador/ast.ex — parser recursive descent, entrada: tokens, saída: AST (tuplas etiquetadas)  
lib/transpilador/semantico.ex — análise semântica single-pass, entrada: AST + env inicial, saída: AST anotado + env final ou erro  
lib/transpilador/codegen.ex — codegen visitor, entrada: AST, saída: string Ruby  
lib/mix/tasks/transpilar.ex — CLI mix transpilar arquivo.exs

**3.2 Pipeline de Transpilação**

O fluxo de dados é linear e unidirecional:  
**Código Elixir (.exs) → [Lexer] → Tokens → [Parser] → AST → [Semântico] → AST + Env → [Codegen] → Código Ruby (.rb) → Execução via `ruby arquivo.rb`**  
Cada fase é pura (sem efeitos colaterais) e testável isoladamente. Erros léxicos, sintáticos ou semânticos interrompem o pipeline com mensagem contextualizada (arquivo, linha, coluna).

**3.3 Representação Intermediária (AST)**

A AST é representada como tuplas etiquetadas (tagged tuples), escolha idiomática em Elixir/Erlang que dispensa structs formais e facilita pattern matching no codegen e semântico. Os nós principais estão organizados por categoria:  
**Programa e módulos:** {:program, corpo}, {:block, stmts}, {:defmodule, nome, corpo}, {:alias, caminho, apelido}.  
**Funções e cláusulas:** {:def, nome, args, guarda, corpo}, {:defp, ...}, {:fn, clausulas}, {:fn_clause, params, guarda, corpo}.  
**Variáveis, literais e coleções:** {:var, nome}, {:literal, valor}, {:tuple, itens}, {:list, itens}, {:list_com_cauda, itens, cauda}, {:map, pares}, {:pair, chave, valor}, {:map_update, mapa, pares}, {:string, partes}, {:sigil, nome, partes, mods}.  
**Chamadas e operadores:** {:call, callee, args}, {:apply, fun, args}, {:dot, receptor, campo}, {:binary, op, esq, dir}, {:unary, op, expr}.  
**Controle de fluxo:** {:if, cond, then, else}, {:case, expr, clausulas}, {:cond, clausulas}, {:with, clausulas, corpo, else}, {:try, corpo, resgates, after}, {:while, cond, corpo}, {:for, geradores, filtros, corpo}, {:rescue_clause, padrao, corpo}.  
**Capturas e patterns avançados:** {:capture, expr}, {:capture_ref, alvo, aridade}, {:placeholder, n}, {:pin, expr}, {:grouping, expr}.  
Esta representação é deliberadamente próxima da sintaxe concreta (concrete syntax tree com desambiguação), o que simplifica o codegen — cada nó sabe como se renderizar em Ruby sem transformações intermediárias complexas.

**3.4 Gerenciamento de Estado na Análise Semântica**

O módulo Semantico mantém um environment (env) implementado como MapSet de nomes de variáveis atualmente em escopo. A função central inferir/2 recebe um nó da AST e o env atual, retorna {:ok, env_atualizado} ou {:error, mensagem}.  
As operações principais são:  
**Binding de patterns:** inferir_padrao/2 extrai variáveis de patterns complexos (tuplas, listas, cons, maps, list_com_cauda) e as adiciona ao env. variaveis_padrao/1 lista os nomes ligados (ignora _).  
**Validação de atribuição:** vincular/2 usa validar_alvo/1 para garantir que o lado esquerdo de = é um alvo válido (variável simples ou pattern destruturing).  
**Escopo de funções:** agrupar_defs/1 agrupa cláusulas por nome (string), não por {tipo,nome}. privado?/1 decide visibilidade: público se existe ao menos um def, privado se todos são defp. Isso resolve o caso real de módulos com def e defp misturados para a mesma função em aridades diferentes.  
**Detecção de unused:** ao final de cada bloco, variáveis no env que não foram lidas geram warning (não bloqueia transpilação).  
O environment é imutável e passado explicitamente — não há estado global —, o que garante determinismo e facilita testes.

**4\. Implementação dos Construtos da Linguagem**

**4.1 Variáveis e Atribuição**

A tradução de atribuições e variáveis exige transformar a semântica funcional de ligações imutáveis do Elixir na atribuição reatribuível do Ruby. Enquanto atribuições simples como x = 1 possuem equivalência direta, o desestruturamento (pattern matching) requer transformações sintáticas específicas para preservar o comportamento original sem adicionar sobrecarga em tempo de execução.

**4.2 Entrada e Saída Padrão**

As funções de entrada e saída padrão do Elixir (disponíveis nos módulos IO e Kernel) são mapeadas para as funções nativas do Kernel do Ruby. Essa abordagem simplifica a execução e mantém o código gerado idiomático, traduzindo chamadas como IO.puts/1 para puts e IO.gets/1 para combinações de print e gets.chomp.

**4.3 Expressões Aritméticas**

A avaliação de expressões aritméticas preserva a precedência e associatividade padrão através da tabela de precedência do parser. Os operadores aritméticos infixos de base (+, -, *, /) possuem equivalência 1:1. No entanto, operações específicas como a divisão inteira (div/2) e o resto da divisão (rem/2) exigem conversão para os métodos equivalentes em Ruby, como o método Integer#div e o operador %.

**4.4 Expressões Lógicas**

As operações lógicas booleanas e de curto-circuito (and, or, not, &&, ||, !) são traduzidas para os operadores lógicos correspondentes em Ruby. Adicionalmente, as funções de verificação de tipo de guarda do Elixir (como is_integer/1, is_list/1 e is_map/1) são encapsuladas como lambdas em Ruby usando o mecanismo kernel_lambda/1, permitindo que sejam passadas como argumentos de alta ordem ou aplicadas diretamente.

**4.5 Estruturas Condicionais**

As estruturas de controle condicional do Elixir oferecem construções expressivas que encontram correspondência direta nas versões modernas do Ruby (2.7+ e 3.x). Blocos if/else são mapeados para if/elsif/else; a construção cond é traduzida em uma cadeia de condições if/elsif; e o comando case alavanca o suporte nativo do Ruby a pattern matching via case ... in. A instrução macro with é reescrita como uma sequência de validações condicionais aninhadas com variáveis temporárias auxiliares.

**4.6 Estruturas de Repetição**

Laços de repetição explícitos e compreenções em Elixir são convertidos tanto para estruturas de repetição imperativas (while) quanto para métodos da API Enumerable do Ruby. Compreensões da forma for a <- list, do: ... utilizam combinações de métodos de produto cartesiano (product), filtragem (select) e mapeamento (map).

**4.7 Funções**

A definição de funções nomeadas no Elixir acomoda aridade múltipla, valores padrão (\\) e cláusulas de guarda (when). No Ruby, essas cláusulas são consolidadas sob um único método de classe (def self.nome), no qual ramificações condicionais internas derivam o comportamento correto com base nos argumentos passados. As funções anônimas (fn ... end) e as sintaxes de captura (&) são convertidas em lambdas do Ruby (->(args) { ... }) ou referências de método (method(:nome)).  
Placeholders &1, &2 → parâmetros p1, p2 na lambda gerada.  
&(expr) → ->(p1...){ expr }.  
&Mod.fun/arity → Mod.method(:fun).  
&local/arity → method(:local).  
&fun(args) ->(*args){ fun(*args) }.  
Kernel builtins capturados (&is_integer/1, etc.) → lambdas nativas via kernel_lambda/1.

**4.8 Módulos e Aliases**

A declaração de módulos com nomes aninhados (ex.: defmodule A.B.C) é desestruturada na árvore de módulos correspondente no Ruby (module A; module B; module C; ... end; end; end). A diretiva alias é registrada no ambiente semântico durante a compilação, permitindo a resolução dos qualificadores de módulo para os seus respectivos apelidos no código gerado.

**4.9 Tratamento de Exceções**

O tratamento de exceções com try/rescue/after é convertido diretamente no bloco begin/rescue/ensure do Ruby. As exceções do Elixir são mapeadas para as suas classes equivalentes na hierarquia do Ruby, convertendo ArithmeticError para ZeroDivisionError, ArgumentError para ArgumentError e mantendo exceções genéricas sob StandardError.

**4.10 Estruturas de Dados**

As coleções nativas do Elixir possuem mapeamentos equivalentes na biblioteca padrão do Ruby: listas e tuplas viram Array; mapas (%{...}) viram Hash; e a estrutura MapSet é traduzida para a classe Set do Ruby. As atualizações funcionais de mapa (%{mapa | chave: valor}) utilizam o método merge para garantir imutabilidade no contexto gerado.

**4.11 Interop Erlang/OTP**

Para chamadas de funções da plataforma Erlang/OTP (como os módulos :math, :timer, :ets e :erlang), o gerador de código implementa emulações puras em Ruby. Por exemplo, chamadas ao módulo de matemática :math.sqrt/1 são redirecionadas para Math.sqrt, e operações com tabelas ETS (:ets.new, :ets.insert, :ets.lookup) são emuladas através de instâncias de tabelas Hash globais.

**5\. Mapeamentos Específicos (Elixir → Ruby)**

**5.1 Kernel / Funções Built-in**

A tradução dos módulos centrais do Elixir para Ruby é realizada através de regras de transformação centralizadas no gerador de código (módulo Codegen). A tabela comparativa a seguir resume as principais equivalências entre as APIs das duas linguagens:

| Categoria / Módulo | Sintaxe Elixir | Equivalente em Ruby |
| :---- | :---- | :---- |
| **Kernel / Built-ins** | IO.puts(x) / to_string(x) | puts(x) / x.to_s |
| **Enum / Iteração** | Enum.map(l, fun) / Enum.reduce(l, acc, fun) | l.map(&fun) / l.reduce(acc, &fun) |
| **Map / Coleções** | Map.get(m, k, default) / Map.put(m, k, v) | m.fetch(k, default) / m.merge({k => v}) |
| **Erlang / OTP** | :math.sqrt(x) / :erlang.garbage_collect() | Math.sqrt(x) / GC.start |

**5.2 Exemplos Práticos de Transpilação (Antes e Depois)**

Para ilustrar o resultado prático da transpilação, o código a seguir apresenta o mapeamento de construções de funções nomeadas com pattern matching e cláusulas de guarda do Elixir para o código Ruby gerado equivalente:  
**Código Elixir de Origem (Antes):**

```
defmodule Matematica do
  def mdc(a, 0), do: a
  def mdc(a, b) when is_integer(a) and is_integer(b) do
    mdc(b, rem(a, b))
  end
end
```

**Código Ruby Gerado (Depois):**

```ruby
module Matematica
  def self.mdc(a, b)
    if b == 0
      a
    elsif a.is_a?(Integer) && b.is_a?(Integer)
      mdc(b, a % b)
    end
  end
end
```

**5.3 Enum / Stream**

Cláusulas específicas por função em `chamada_modulo("Enum", funcao, args, n)`. Funções não mapeadas explicitamente caem na cláusula genérica `enum.funcao(*args)`.

**5.4 Map / MapSet**

Ver Seção 4.10. `Map.get/3` com default usa `fetch` Ruby.

**5.5 Float / Integer / String**

`String.length` → `.length`; `String.slice` → `[i, len]` ou `[range]`; `String.join` → `.join`; `String.duplicate` → `*`.

**5.6 Task / Process**

`Task.async_stream(enum, fn, opts)` → `enum.map(&fn).map{|v| [:ok, v]}` (execução sequencial, ignora `max_concurrency` e outras opções).

**6\. Análise Semântica e Validações**

**6.1 Inferência de Variáveis e Escopo**

A análise semântica é executada em uma única passagem (single-pass) através da função Semantico.inferir/2, que percorre recursivamente a AST mantendo o estado do escopo através de um conjunto de variáveis ligadas (MapSet). As construções de ligação (como parâmetros de função, atribuições de pattern matching e cláusulas de blocos case e with) expandem o escopo ativo, garantindo que qualquer tentativa de referência a identificadores não declarados seja identificada previamente.

**6.2 Detecção de Variáveis Não Utilizadas**

Ao término do processamento de cada bloco de código, a etapa semântica inspeciona o conjunto de variáveis declaradas em contraste com as variáveis efetivamente acessadas. Identificadores que foram declarados mas não utilizados (e que não iniciem com o caractere sublinhado _) emitem alertas de compilação sem interromper a transpilação.

**6.3 Validação de Alvos de Atribuição**

A função de verificação validar_alvo/1 assegura a integridade das operações de atribuição. São considerados alvos válidos: variáveis simples ({:var, nome}), tuplas, listas e mapas em posições de desestruturamento. Tentativas de atribuição a literais, chamadas de função ou expressões arbitrárias são rejeitadas com erros semânticos apropriados.

**6.4 Agrupamento de Cláusulas de Função**

Através de agrupar_defs/1, cláusulas de função com o mesmo nome são consolidadas em uma única estrutura de método em Ruby. A visibilidade final do método gerado é definida pela função privado?/1: a função permanece pública se ao menos uma de suas cláusulas for declarada com def, tornando-se privada apenas quando todas as cláusulas forem estritamente definidas com defp.

**7\. Testes e Validação**

**7.1 Suite de Testes Automatizados**

73 testes em test/transpilador/codegen_test.exs cobrindo: codegen de expressões, statements, patterns, captures, módulos, mapeamentos Enum/Map/Kernel, erros léxicos/sintáticos. mix test → 72 passing, 1 failing (teste esperava for não suportado; agora implementado).

**7.2 Exemplos de Validação (13 programas)**

Os arquivos em exemplos-origem/ serviram como validação final e regressão. Todos transpilaram e executaram com sucesso:

| # | Arquivo | Construtos Principais |  |
| :---- | :---- | :---- | :---- |
| 01 | 01_tipos_basicos.exs | vars, IO, aritmética, if, gets |  |
| 02 | 02_tipos_compostos.exs | listas, tuplas, maps, Enum, case |  |
| 03 | 03_funcoes_e_condicionais.exs | def/defp, guards, recursão, cond |  |
| 04 | 04_lacos.exs | while, for, Enum.each/map, IO |  |
| 05 | 05_funcoes_e_subprogramas.exs | funções anônimas, closures, captures |  |
| 06 | 06_funcoes_anonimas_e_closurese.exs | &(...) placeholders, &name/arity, Enum.reduce |  |
| 07 | 07_mdc.exs | try/rescue/after, with, pin, captures multi-placeholder |  |
| 08 | 08_mmc.exs | :ets, for comprehensions, Task.async_stream |  |
| 09 | 09_par_impar.exs | case, guard, IO |  |
| 10 | 10_calculo_area.exs | funções, pattern matching, aritmética |  |
| 11 | 11_crivo_eratostenes.exs | :math, MapSet, Enum.sort, Task, recursão |  |
| 12 | 12_quicksort.exs | recursão, cons `[h | t]`, Enum.sort asc/desc, paralelismo |  |
| 13 | 13_recursao_de_cauda.exs | tail recursion, accumulators, IO |  |

Exemplos 01–05 exigem stdin interativo (gets); 06–13 rodam headless.

**7.3 Cobertura de Construtos Obrigatórios**

| Requisito | Coberto? |
| :---- | :---- |
| Declaração/atribuição de variáveis | Sim |
| Entrada e saída padrão | Sim |
| Expressões aritméticas (4 ops) | Sim |
| Expressões lógicas (E, OU, NÃO) | Sim |
| Comando condicional (if/else, case) | Sim |
| Comando de repetição (for, while, Enum) | Sim |
| Função com parâmetros (posicionais/nomeados) | Sim |

**8\. Limitações e Trabalhos Futuros**

**8.1 Recursos Não Implementados**

throw/catch (controle de fluxo não-excepcional), receive/after (message passing), macros (defmacro, quote/unquote), protocolos e behaviours, sigils customizados, comprehensions com múltiplos geradores e filtros complexos (suporte básico apenas), super em módulos, structs %Struct{}, separador _ em números (1_000_000).

**8.2 Issues Conhecidos**

Warning de cláusulas codigo/2 fora de ordem (estético). Precedência de .. (range) exige parênteses extras. Task.async_stream executa sequencialmente. :ets usa Hash global — não persistente, não distribuído. Float.parse/Integer.parse wrapper retorna tupla [val, ""] — difere semântica Elixir ({:ok, val} / :error).

**8.3 Sugestões de Evolução**

**Modelo de atores nativo em Ruby (Reactors):** o Ruby já possui uma abstração de atores leves chamada **Reactor** (padrão *Reactor pattern*), implementada nativamente via `Fiber` + `Thread::Queue` e amplamente usada em bibliotecas como `Async`, `Celluloid`, `Sidekiq` e `Concurrent Ruby`. Um *Reactor* é um loop de eventos single-threaded que gerencia múltiplas *fibers* (corrotinas cooperativas), cada uma agindo como um "ator" isolado: tem sua própria caixa de correio (*mailbox*), processa mensagens sequencialmente e pode fazer *yield* cooperativo em operações de I/O sem bloquear a thread.

**Como aplicar no transpilador:** ao invés de mapear `Task.async_stream` para `.map` sequencial, o codegen poderia gerar código que instancia um `Async::Reactor`, cria *tasks* (fibers) para cada item do stream, e usa `Async::Queue`/`Channel` para passagem de mensagens — preservando a semântica de concorrência do Elixir (isolamento, passagem de mensagens, backpressure). `spawn` viraria `Async { ... }`, `send(pid, msg)` viraria `queue << msg`, `receive do ... end` viraria `queue.pop` dentro de um loop de fiber. Isso permitiria transpilar código Elixir concorrente (pipelines, pools, supervisão) com **fidelidade comportamental real**, não apenas sintática.

**9\. Conclusão**

**9.1 Resumo das Conquistas**

Transpilador funcional Elixir → Ruby cobrindo 100% dos construtos obrigatórios da especificação acadêmica. 13 programas de validação transpilados e executados com sucesso. 73 testes automatizados garantindo regressão. Arquitetura modular (lexer, parser, semântico, codegen) seguindo princípios de compiladores clássicos. Mapeamento idiomático aproveitando recursos nativos do Ruby 3 (pattern matching `in`, pin `^`, `Integer#div`, `Range#map`, `Set`, `GC`).

**9.2 Lições Aprendidas**

A proximidade sintática (Ruby-like) esconde diferenças semânticas profundas (imutabilidade, actors vs threads, pattern matching nativo vs `case in`). Pattern matching é o construto mais desafiador: requer codegen de `case in` + semântico de binding + parser de patterns aninhados (cons, tuplas, maps, pin). Capturas `&` exigem análise de placeholders fora de ordem (`&mdc(&2,&1)`) e mapeamento de kernel builtins para lambdas Ruby. Agrupamento de funções por nome (não por `{tipo,nome}`) resolve o problema real de `def`/`defp` misturados com aridades diferentes.

**9.3 Considerações Finais**

Este trabalho demonstra que, embora Elixir e Ruby compartilhem DNA sintático (não por acaso — José Valim trouxe a "alma Ruby" para a BEAM), a transpilação fiel exige decisões de design em cada fronteira semântica: imutabilidade → reatribuição de variáveis; actors → threads/sequencial; pattern matching nativo → `case in`; exceções como valores → `raise`/`rescue`. O resultado é uma ferramenta que ensina compiladores (fases bem delimitadas, testes, exemplos) e ilustra a relação histórica entre as duas linguagens — do Ruby nasceu o Elixir; deste transpilador, o Elixir volta a falar Ruby.

**10 Referências**

1. Elixir Programming Language. Disponível em: https://elixir-lang.org/
2. Ruby Programming Language. Disponível em: https://www.ruby-lang.org/
3. Erlang/OTP Documentation. Disponível em: https://www.erlang.org/doc/
4. Async Gem Documentation. Disponível em: https://github.com/socketry/async
5. Concurrent Ruby. Disponível em: https://github.com/ruby-concurrency/concurrent-ruby

**11\. Apêndices**

**A. Gramática (Resumo)**

```
program       → defmodule* | stmt*
defmodule     → "defmodule" alias "do" block "end"
block         → stmt* ("end" | "else" | "rescue" | "after")
stmt          → expr | def | defp | alias | if | case | cond | with | try | while | for | assign
expr          → binary (precedência) | unary | call | apply | capture | literal | var | tuple | list | map | block_fn
assign        → pattern "=" expr
pattern       → var | "_" | literal | tuple | list | list_cons | map | pin
binary        → expr op expr        # op ∈ {+, -, *, /, div, rem, &&, ||, and, or, ==, !=, <, >, <=, >=, in, <-}
unary         → op expr             # op ∈ {!, not, -}
call          → var "(" args? ")" | dot "(" args? ")"
dot           → atom "." var | var "." var | expr "." var
apply         → expr "." "(" args ")"   # fun.(args)
capture       → "&" (placeholder | "(" expr ")" | var "/" arity | var "(" args ")" | dot "/" arity)
placeholder   → "&" integer
pin           → "^" var
if            → "if" expr ("do" block ("else" block)? "end") | "if" expr "," "do:" expr ("," "else:" expr)?
case          → "case" expr "do" clause* "end"
clause        → pattern ("when" expr)? "->" block
cond          → "cond" "do" ("if" expr "->" block)* "end"
with          → "with" with_clause* ("," "do" block)? ("else" block)? "end"
with_clause   → pattern "<-" expr | expr
try           → "try" "do" block ("rescue" rescue_clause*)? ("after" block)? "end"
rescue_clause → pattern "->" block
while         → "while" expr "do" block "end"
for           → "for" for_clause* ("," "do:" expr | "do" block "end")
for_clause    → pattern "<-" expr | expr
def           → "def" name "(" params? ")" ("when" expr)? "do" block "end"
defp          → "defp" name "(" params? ")" ("when" expr)? "do" block "end"
params        → param ("," param)*
param         → var ("\\" expr)? | pattern
alias         → "alias" module ("," "as:" var)?
literal       → integer | float | string | atom | nil | true | false
tuple         → "{" expr* "}"
list          → "[" expr* "]" | "[" expr* "|" expr "]"
map           → "%{" pair* "}"
pair          → key "=>" expr | atom ":" expr
```

**B. AST — Principais Nós**

(Ver [Seção 3.3 — Representação Intermediária (AST)](#bookmark=id.srtlp1dvzcm8))

**C. Como Executar / Comandos**

**C.1 Pré-requisitos do Ambiente**

Para compilar, testar e executar o transpilador e os scripts gerados, é necessário instalar as linguagens Elixir (v1.15 ou superior, exigindo Erlang/OTP 27.0+) e Ruby (v3.4 ou superior).

**C.2 Instalação das Ferramentas por Sistema Operacional**

Abaixo estão descritos os comandos de instalação para macOS, GNU/Linux e Windows.

| Sistema Operacional | Instalação do Elixir | Instalação do Ruby |
| :---- | :---- | :---- |
| **macOS** | brew install elixir | brew install ruby |
| **Ubuntu / Debian** | sudo apt install elixir erlang | sudo apt install ruby-full |
| **Fedora** | sudo dnf install elixir erlang | sudo dnf install ruby |
| **Windows (Scoop / Choco)** | scoop install erlang elixir | choco install ruby / RubyInstaller |

**C.3 Instalação via Script de Instalação (Windows PowerShell)**

Em ambientes Windows sem gerenciadores de pacotes, pode-se executar os scripts oficiais de instalação para definir o ambiente:

```sh
curl.exe -fsSO https://elixir-lang.org/install.bat
.\install.bat elixir@1.20.5 otp@29.1
$installs_dir = "$env:USERPROFILE\.elixir-install\installs"
$env:PATH = "$installs_dir\otp\29.1\bin;$env:PATH"
$env:PATH = "$installs_dir\elixir\1.20.5-otp-29\bin;$env:PATH"
```

**C.4 Verificação das Versões**

Após a instalação, confirme a disponibilidade das ferramentas no terminal:

```sh
elixir -v     # Esperado: Elixir 1.15+ (Erlang/OTP 27+)
ruby -v       # Esperado: ruby 3.4.x+
```

**C.5 Compilação, Testes e Execução do Projeto**

Para compilar o código do transpilador, executar os testes de regressão e transpilar/executar os exemplos em Ruby, utilize a sequência de comandos abaixo:

```sh
# 1. Compilar o projeto Elixir
mix compile

# 2. Executar a suíte de testes automatizados (73 testes unitários)
mix test

# 3. Transpilar um arquivo Elixir de origem para Ruby
mix transpilar exemplos-origem/07_mdc.exs

# 4. Executar o script Ruby gerado
ruby exemplos-origem/07_mdc.rb
```

**D. Código-Fonte dos Exemplos**

Os 13 arquivos .exs originais residem em exemplos-origem/ e são a entrada oficial do transpilador. Os .rb gerados não são versionados (.gitignore).

[image1]: <data:image/png;base64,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...