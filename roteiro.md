# Roteiro da apresentação — Transpilador Elixir → Ruby

## Por que transpilar de Elixir para Ruby?

Transpilar de Elixir para Ruby é importante porque aproxima dois ecossistemas que têm sintaxe parecida, mas rodam em ambientes diferentes: Elixir executa na BEAM, com foco em concorrência e tolerância a falhas, enquanto Ruby é muito usado em aplicações web e no ecossistema Rails. Com um transpilador, parte da lógica escrita em Elixir pode ser reaproveitada em projetos Ruby sem ser reescrita manualmente, reduzindo trabalho repetitivo e erros de tradução. Isso ajuda em migrações graduais, integração com código legado e reutilização de regras de negócio. Além disso, o processo deixa explícitas as diferenças entre as linguagens — como imutabilidade, pattern matching e concorrência — e exige validar o comportamento do código gerado, em vez de apenas trocar a sintaxe.

## Slide 1: Visão geral, estado atual e futuro

**Duração sugerida:** 2 a 3 minutos

### Abertura

> “Esse projeto é um transpilador: um programa escrito em Elixir que lê código Elixir e tem como objetivo gerar código Ruby equivalente. A ideia não é só trocar palavras, é entender a estrutura do programa antes de reescrevê-lo.”

### Como funciona

> “A entrada é um código Elixir, seja uma string ou um arquivo `.ex`. Ele passa por um fluxo: primeiro o texto vira tokens, depois os tokens viram uma AST, que é a árvore com a estrutura do programa, e por fim fazemos uma validação semântica. A última etapa, que ainda vem a seguir, é transformar essa árvore em Ruby.”
>
> “Hoje a saída do projeto é a AST e a validação. A saída final será um arquivo `.rb`.”

### Estado atual

> “A base já está pronta. O lexer reconhece números, átomos, strings, sigils e interpolação. O parser já entende expressões, coleções, chamadas, módulos, funções, `if`, `case`, `cond`, funções anônimas, guardas e múltiplas cláusulas. A análise semântica já controla escopos e detecta variável usada antes de ser definida. O lexer tem 36 testes passando, e o parser e o semântico foram validados em demos.”
>
> “O que ainda não existe é a geração do Ruby.”

### Futuro

> “Os próximos passos são: criar o codegen, montar uma CLI para transformar um `.ex` em `.rb`, validar o Ruby gerado e ampliar a sintaxe suportada. A validação mais importante será comparar o comportamento do programa em Elixir com o do Ruby gerado.”

### Transição

> “Agora vou mostrar o que já foi construído por dentro, no código Elixir.”

---

## Slide 2: O que já construímos no código Elixir

**Duração sugerida:** 3 a 4 minutos

### Lexer

> “O lexer transforma o texto em tokens. Cada token guarda o tipo, o texto original, o valor e a posição no código. A leitura é feita com recursão e pattern matching em binários.”
>
> “Uma decisão importante é o maximal munch: quando encontramos `=`, precisamos verificar primeiro se é `===` ou `==`, para não separar o operador errado.”
>
> “Strings e sigils são quebrados em partes: início, texto, interpolação e fim. Isso facilita o parser trabalhar com `#{...}` depois.”

### Parser

> “O parser usa uma técnica chamada precedence climbing. A função `expressao` lê um elemento primário e depois vai juntando operadores conforme a precedência e a associatividade de cada um.”
>
> “Por isso, em `1 + 2 * 3`, a multiplicação fica mais profunda na árvore que a soma. A AST é representada por tuplas marcadas, como `{:binary, :plus, ...}`, o que combina muito bem com pattern matching em Elixir.”
>
> “Além das expressões, o parser já monta statements, blocos, funções, guardas e múltiplas cláusulas.”

### Decisões técnicas

> “Como o lexer não gera um token de newline, usamos a linha dos tokens para separar cláusulas e decidir quando uma chamada sem parênteses realmente tem argumentos.”
>
> “Na análise semântica, percorremos a AST com um `MapSet` de variáveis. Cada módulo, função e cláusula tem seu próprio escopo. Nomes com maiúscula são tratados como módulos, não como variáveis, e padrões ligam variáveis dentro das cláusulas.”
>
> “Os erros são devolvidos como `{:ok, info}` ou `{:error, mensagem}`, usando `throw` e `catch` para interromper a análise quando necessário.”

### Fechamento

> “O código está dividido em módulos pequenos: `Token`, `Lexer`, `Ast` e `Semantico`. Com essa base pronta, o próximo passo natural é percorrer essa mesma AST e gerar o Ruby.”
