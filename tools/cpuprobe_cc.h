/*
 * Copyright (c) 2026 Stance-git
 * SPDX-License-Identifier: AGPL-3.0-only
 *
 * Self-contained Freestanding C11-Subset -> AST -> CFG/SSA -> Optimizer ->
 * amd64_sysv Register Allocator & Machine-Code Compiler Micro-Engine.
 *
 * Modeled after SPEC CPU 502.gcc_r cross-target determinism: regardless of
 * whether the host CPU is x86_64, aarch64, or riscv64, every worker compiles
 * the exact same in-memory C source corpus through lexing, symbol-table
 * interning, recursive-descent AST parsing, SSA IR lowering, 3 optimization
 * passes (constant/algebraic folding, hash-based CSE/GVN, backward-liveness
 * DCE), linear-scan register allocation (10 System-V GPRs + stack spill), and
 * amd64_sysv binary code emission.
 */
#ifndef SDP_CPUPROBE_CC_H
#define SDP_CPUPROBE_CC_H

/* ---------------- Arena Allocator (Zero libc malloc needed) ---------------- */
typedef struct {
    unsigned char *base;
    size_t cap;
    size_t off;
} cc_arena_t;

static inline void cc_arena_init(cc_arena_t *a, void *buf, size_t cap) {
    a->base = (unsigned char *)buf;
    a->cap = cap;
    a->off = 0;
}

static void *cc_alloc_raw(cc_arena_t *a, size_t sz) {
    sz = (sz + 7ULL) & ~7ULL;
    if (a->off + sz > a->cap) return (void *)0;
    unsigned char *p = a->base + a->off;
    a->off += sz;
    return (void *)p;
}

static void *cc_alloc(cc_arena_t *a, size_t sz) {
    unsigned char *p = (unsigned char *)cc_alloc_raw(a, sz);
    if (!p) return (void *)0;
    for (size_t i = 0; i < sz; i++) p[i] = 0;
    return (void *)p;
}

/* ---------------- Token & Lexer Definitions ---------------- */
enum {
    TK_EOF = 0,
    TK_NUM,
    TK_IDENT,
    TK_INT,
    TK_LONG,
    TK_VOID,
    TK_IF,
    TK_ELSE,
    TK_WHILE,
    TK_FOR,
    TK_RETURN,
    TK_PLUS,
    TK_MINUS,
    TK_STAR,
    TK_SLASH,
    TK_MOD,
    TK_AMP,
    TK_PIPE,
    TK_CARET,
    TK_TILDE,
    TK_BANG,
    TK_SHL,
    TK_SHR,
    TK_EQ,
    TK_NE,
    TK_LT,
    TK_LE,
    TK_GT,
    TK_GE,
    TK_LAND,
    TK_LOR,
    TK_ASSIGN,
    TK_ADDEQ,
    TK_SUBEQ,
    TK_XOREQ,
    TK_INC,
    TK_DEC,
    TK_LPAREN,
    TK_RPAREN,
    TK_LBRACE,
    TK_RBRACE,
    TK_LBRACK,
    TK_RBRACK,
    TK_SEMI,
    TK_COMMA
};

typedef struct {
    uint32_t kind;
    uint32_t sym_id;
    long val;
} cc_tok_t;

#define CC_SYM_BUCKETS 256
typedef struct cc_sym_s {
    uint64_t hash;
    const char *str;
    uint32_t len;
    uint32_t id;
    struct cc_sym_s *next;
} cc_sym_t;

typedef struct {
    cc_arena_t *arena;
    const char *src;
    size_t len;
    size_t pos;
    cc_sym_t *buckets[CC_SYM_BUCKETS];
    uint32_t next_sym_id;
    cc_tok_t *toks;
    uint32_t n_toks;
    uint32_t max_toks;
} cc_lex_t;

static int cc_str_eq(const char *a, const char *b, uint32_t n) {
    for (uint32_t i = 0; i < n; i++) {
        if (a[i] != b[i]) return 0;
    }
    return 1;
}

static uint32_t cc_intern_sym(cc_lex_t *lx, const char *s, uint32_t len) {
    uint64_t h = 1469598103934665603ULL;
    for (uint32_t i = 0; i < len; i++) {
        h ^= (unsigned char)s[i];
        h *= 1099511628211ULL;
    }
    uint32_t b = (uint32_t)(h & (CC_SYM_BUCKETS - 1));
    for (cc_sym_t *it = lx->buckets[b]; it; it = it->next) {
        if (it->hash == h && it->len == len && cc_str_eq(it->str, s, len)) {
            return it->id;
        }
    }
    cc_sym_t *nd = (cc_sym_t *)cc_alloc(lx->arena, sizeof(cc_sym_t));
    if (!nd) return 0;
    nd->hash = h;
    nd->str = s;
    nd->len = len;
    nd->id = ++lx->next_sym_id;
    nd->next = lx->buckets[b];
    lx->buckets[b] = nd;
    return nd->id;
}

static void cc_emit_tok(cc_lex_t *lx, uint32_t kind, uint32_t sym, long val) {
    if (lx->max_toks == 0) return;
    if (kind != TK_EOF) {
        /* Always keep the final slot reserved for TK_EOF so parser termination is guaranteed */
        if (lx->n_toks + 1 >= lx->max_toks) return;
    } else if (lx->n_toks >= lx->max_toks) {
        lx->n_toks = lx->max_toks - 1;
    }
    cc_tok_t *t = &lx->toks[lx->n_toks++];
    t->kind = kind;
    t->sym_id = sym;
    t->val = val;
}

static int cc_tokenize(cc_lex_t *lx) {
    const char *s = lx->src;
    size_t n = lx->len, i = 0;
    while (i < n) {
        char c = s[i];
        if (c == ' ' || c == '\t' || c == '\r' || c == '\n') { i++; continue; }
        if (c == '/' && i + 1 < n && s[i + 1] == '/') {
            i += 2;
            while (i < n && s[i] != '\n') i++;
            continue;
        }
        if (c == '/' && i + 1 < n && s[i + 1] == '*') {
            i += 2;
            while (i + 1 < n && !(s[i] == '*' && s[i + 1] == '/')) i++;
            i += (i + 1 < n) ? 2 : 1;
            continue;
        }
        if (c >= '0' && c <= '9') {
            unsigned long uv = 0;
            if (c == '0' && i + 1 < n && (s[i + 1] == 'x' || s[i + 1] == 'X')) {
                i += 2;
                while (i < n) {
                    char d = s[i];
                    if (d >= '0' && d <= '9') uv = (uv << 4) | (unsigned long)(d - '0');
                    else if (d >= 'a' && d <= 'f') uv = (uv << 4) | (unsigned long)(d - 'a' + 10);
                    else if (d >= 'A' && d <= 'F') uv = (uv << 4) | (unsigned long)(d - 'A' + 10);
                    else break;
                    i++;
                }
            } else {
                while (i < n && s[i] >= '0' && s[i] <= '9') {
                    uv = uv * 10UL + (unsigned long)(s[i] - '0');
                    i++;
                }
            }
            while (i < n && (s[i] == 'u' || s[i] == 'U' || s[i] == 'l' || s[i] == 'L')) i++;
            cc_emit_tok(lx, TK_NUM, 0, (long)uv);
            continue;
        }
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_') {
            size_t st = i++;
            while (i < n && ((s[i] >= 'a' && s[i] <= 'z') || (s[i] >= 'A' && s[i] <= 'Z') ||
                             (s[i] >= '0' && s[i] <= '9') || s[i] == '_')) {
                i++;
            }
            uint32_t ln = (uint32_t)(i - st);
            const char *id = s + st;
            if (ln == 3 && cc_str_eq(id, "int", 3)) cc_emit_tok(lx, TK_INT, 0, 0);
            else if (ln == 4 && cc_str_eq(id, "long", 4)) cc_emit_tok(lx, TK_LONG, 0, 0);
            else if (ln == 4 && cc_str_eq(id, "void", 4)) cc_emit_tok(lx, TK_VOID, 0, 0);
            else if (ln == 2 && cc_str_eq(id, "if", 2)) cc_emit_tok(lx, TK_IF, 0, 0);
            else if (ln == 4 && cc_str_eq(id, "else", 4)) cc_emit_tok(lx, TK_ELSE, 0, 0);
            else if (ln == 5 && cc_str_eq(id, "while", 5)) cc_emit_tok(lx, TK_WHILE, 0, 0);
            else if (ln == 3 && cc_str_eq(id, "for", 3)) cc_emit_tok(lx, TK_FOR, 0, 0);
            else if (ln == 6 && cc_str_eq(id, "return", 6)) cc_emit_tok(lx, TK_RETURN, 0, 0);
            else cc_emit_tok(lx, TK_IDENT, cc_intern_sym(lx, id, ln), 0);
            continue;
        }
        char n1 = (i + 1 < n) ? s[i + 1] : 0;
        if (c == '<' && n1 == '<') { cc_emit_tok(lx, TK_SHL, 0, 0); i += 2; continue; }
        if (c == '>' && n1 == '>') { cc_emit_tok(lx, TK_SHR, 0, 0); i += 2; continue; }
        if (c == '=' && n1 == '=') { cc_emit_tok(lx, TK_EQ, 0, 0); i += 2; continue; }
        if (c == '!' && n1 == '=') { cc_emit_tok(lx, TK_NE, 0, 0); i += 2; continue; }
        if (c == '<' && n1 == '=') { cc_emit_tok(lx, TK_LE, 0, 0); i += 2; continue; }
        if (c == '>' && n1 == '=') { cc_emit_tok(lx, TK_GE, 0, 0); i += 2; continue; }
        if (c == '&' && n1 == '&') { cc_emit_tok(lx, TK_LAND, 0, 0); i += 2; continue; }
        if (c == '|' && n1 == '|') { cc_emit_tok(lx, TK_LOR, 0, 0); i += 2; continue; }
        if (c == '+' && n1 == '=') { cc_emit_tok(lx, TK_ADDEQ, 0, 0); i += 2; continue; }
        if (c == '-' && n1 == '=') { cc_emit_tok(lx, TK_SUBEQ, 0, 0); i += 2; continue; }
        if (c == '^' && n1 == '=') { cc_emit_tok(lx, TK_XOREQ, 0, 0); i += 2; continue; }
        if (c == '+' && n1 == '+') { cc_emit_tok(lx, TK_INC, 0, 0); i += 2; continue; }
        if (c == '-' && n1 == '-') { cc_emit_tok(lx, TK_DEC, 0, 0); i += 2; continue; }
        i++;
        switch (c) {
            case '+': cc_emit_tok(lx, TK_PLUS, 0, 0); break;
            case '-': cc_emit_tok(lx, TK_MINUS, 0, 0); break;
            case '*': cc_emit_tok(lx, TK_STAR, 0, 0); break;
            case '/': cc_emit_tok(lx, TK_SLASH, 0, 0); break;
            case '%': cc_emit_tok(lx, TK_MOD, 0, 0); break;
            case '&': cc_emit_tok(lx, TK_AMP, 0, 0); break;
            case '|': cc_emit_tok(lx, TK_PIPE, 0, 0); break;
            case '^': cc_emit_tok(lx, TK_CARET, 0, 0); break;
            case '~': cc_emit_tok(lx, TK_TILDE, 0, 0); break;
            case '!': cc_emit_tok(lx, TK_BANG, 0, 0); break;
            case '<': cc_emit_tok(lx, TK_LT, 0, 0); break;
            case '>': cc_emit_tok(lx, TK_GT, 0, 0); break;
            case '=': cc_emit_tok(lx, TK_ASSIGN, 0, 0); break;
            case '(': cc_emit_tok(lx, TK_LPAREN, 0, 0); break;
            case ')': cc_emit_tok(lx, TK_RPAREN, 0, 0); break;
            case '{': cc_emit_tok(lx, TK_LBRACE, 0, 0); break;
            case '}': cc_emit_tok(lx, TK_RBRACE, 0, 0); break;
            case '[': cc_emit_tok(lx, TK_LBRACK, 0, 0); break;
            case ']': cc_emit_tok(lx, TK_RBRACK, 0, 0); break;
            case ';': cc_emit_tok(lx, TK_SEMI, 0, 0); break;
            case ',': cc_emit_tok(lx, TK_COMMA, 0, 0); break;
            default: return -1;
        }
    }
    cc_emit_tok(lx, TK_EOF, 0, 0);
    return 0;
}

/* ---------------- AST Nodes & Recursive-Descent Parser ---------------- */
enum {
    AST_NUM = 1,
    AST_VAR,
    AST_INDEX,
    AST_UNARY,
    AST_BINOP,
    AST_ASSIGN,
    AST_IDX_ASSIGN,
    AST_CALL,
    AST_DECL,
    AST_BLOCK,
    AST_IF,
    AST_WHILE,
    AST_FOR,
    AST_RETURN,
    AST_EXPR_STMT,
    AST_FUNC
};

typedef struct cc_ast_s {
    uint32_t kind;
    uint32_t op;
    uint32_t sym_id;
    uint32_t arr_len;
    long val;
    struct cc_ast_s *lhs;
    struct cc_ast_s *rhs;
    struct cc_ast_s *cond;
    struct cc_ast_s *body;
    struct cc_ast_s *els;
    struct cc_ast_s *init;
    struct cc_ast_s *step;
    struct cc_ast_s *args[6];
    uint32_t n_args;
    uint32_t params[6];
    uint32_t n_params;
    struct cc_ast_s *next;
} cc_ast_t;

typedef struct {
    cc_arena_t *arena;
    cc_tok_t *toks;
    uint32_t pos;
    uint32_t n_toks;
    int err;
} cc_parser_t;

static inline cc_tok_t *cc_peek(cc_parser_t *p) {
    return &p->toks[p->pos < p->n_toks ? p->pos : p->n_toks - 1];
}
static inline cc_tok_t *cc_next(cc_parser_t *p) {
    cc_tok_t *t = cc_peek(p);
    if (p->pos + 1 < p->n_toks) p->pos++;
    return t;
}
static inline int cc_eat(cc_parser_t *p, uint32_t kind) {
    if (cc_peek(p)->kind == kind) { cc_next(p); return 1; }
    return 0;
}
static inline void cc_expect(cc_parser_t *p, uint32_t kind) {
    if (!cc_eat(p, kind)) p->err = 1;
}
static cc_ast_t *cc_new_ast(cc_parser_t *p, uint32_t kind) {
    cc_ast_t *n = (cc_ast_t *)cc_alloc(p->arena, sizeof(cc_ast_t));
    if (!n) { p->err = 1; return (cc_ast_t *)0; }
    n->kind = kind;
    return n;
}

static cc_ast_t *cc_parse_expr(cc_parser_t *p);
static cc_ast_t *cc_parse_stmt(cc_parser_t *p);

static cc_ast_t *cc_parse_primary(cc_parser_t *p) {
    cc_tok_t *t = cc_peek(p);
    if (t->kind == TK_NUM) {
        cc_next(p);
        cc_ast_t *n = cc_new_ast(p, AST_NUM);
        if (n) n->val = t->val;
        return n;
    }
    if (t->kind == TK_LPAREN) {
        cc_next(p);
        cc_ast_t *e = cc_parse_expr(p);
        cc_expect(p, TK_RPAREN);
        return e;
    }
    if (t->kind == TK_IDENT) {
        uint32_t sym = t->sym_id;
        cc_next(p);
        if (cc_eat(p, TK_LPAREN)) {
            cc_ast_t *c = cc_new_ast(p, AST_CALL);
            if (!c) return c;
            c->sym_id = sym;
            if (!cc_eat(p, TK_RPAREN)) {
                do {
                    cc_ast_t *arg = cc_parse_expr(p);
                    if (c->n_args < 6) c->args[c->n_args++] = arg;
                } while (cc_eat(p, TK_COMMA));
                cc_expect(p, TK_RPAREN);
            }
            return c;
        }
        if (cc_eat(p, TK_LBRACK)) {
            cc_ast_t *ix = cc_parse_expr(p);
            cc_expect(p, TK_RBRACK);
            cc_ast_t *n = cc_new_ast(p, AST_INDEX);
            if (n) { n->sym_id = sym; n->lhs = ix; }
            return n;
        }
        cc_ast_t *v = cc_new_ast(p, AST_VAR);
        if (v) v->sym_id = sym;
        if (cc_eat(p, TK_INC)) {
            cc_ast_t *one = cc_new_ast(p, AST_NUM);
            cc_ast_t *add = cc_new_ast(p, AST_BINOP);
            cc_ast_t *asg = cc_new_ast(p, AST_ASSIGN);
            if (one && add && asg) {
                one->val = 1;
                add->op = TK_PLUS; add->lhs = v; add->rhs = one;
                asg->sym_id = sym; asg->rhs = add;
                return asg;
            }
        } else if (cc_eat(p, TK_DEC)) {
            cc_ast_t *one = cc_new_ast(p, AST_NUM);
            cc_ast_t *sub = cc_new_ast(p, AST_BINOP);
            cc_ast_t *asg = cc_new_ast(p, AST_ASSIGN);
            if (one && sub && asg) {
                one->val = 1;
                sub->op = TK_MINUS; sub->lhs = v; sub->rhs = one;
                asg->sym_id = sym; asg->rhs = sub;
                return asg;
            }
        }
        return v;
    }
    p->err = 1;
    cc_next(p);
    return cc_new_ast(p, AST_NUM);
}

static cc_ast_t *cc_parse_unary(cc_parser_t *p) {
    uint32_t k = cc_peek(p)->kind;
    if (k == TK_MINUS || k == TK_TILDE || k == TK_BANG) {
        cc_next(p);
        cc_ast_t *u = cc_new_ast(p, AST_UNARY);
        if (u) { u->op = k; u->lhs = cc_parse_unary(p); }
        return u;
    }
    return cc_parse_primary(p);
}

static int cc_bin_prec(uint32_t k) {
    switch (k) {
        case TK_STAR: case TK_SLASH: case TK_MOD: return 10;
        case TK_PLUS: case TK_MINUS: return 9;
        case TK_SHL: case TK_SHR: return 8;
        case TK_LT: case TK_LE: case TK_GT: case TK_GE: return 7;
        case TK_EQ: case TK_NE: return 6;
        case TK_AMP: return 5;
        case TK_CARET: return 4;
        case TK_PIPE: return 3;
        case TK_LAND: return 2;
        case TK_LOR: return 1;
        default: return 0;
    }
}

static cc_ast_t *cc_parse_bin(cc_parser_t *p, int min_prec) {
    cc_ast_t *lhs = cc_parse_unary(p);
    while (!p->err) {
        uint32_t op = cc_peek(p)->kind;
        int prec = cc_bin_prec(op);
        if (prec < min_prec || prec == 0) break;
        cc_next(p);
        cc_ast_t *rhs = cc_parse_bin(p, prec + 1);
        cc_ast_t *b = cc_new_ast(p, AST_BINOP);
        if (!b) return lhs;
        b->op = op;
        b->lhs = lhs;
        b->rhs = rhs;
        lhs = b;
    }
    return lhs;
}

static cc_ast_t *cc_parse_expr(cc_parser_t *p) {
    cc_ast_t *lhs = cc_parse_bin(p, 1);
    if (!lhs) return lhs;
    uint32_t k = cc_peek(p)->kind;
    if (k == TK_ASSIGN || k == TK_ADDEQ || k == TK_SUBEQ || k == TK_XOREQ) {
        cc_next(p);
        cc_ast_t *rhs = cc_parse_expr(p);
        if (k != TK_ASSIGN) {
            cc_ast_t *b = cc_new_ast(p, AST_BINOP);
            if (b) {
                b->op = (k == TK_ADDEQ) ? TK_PLUS : (k == TK_SUBEQ ? TK_MINUS : TK_CARET);
                b->lhs = lhs;
                b->rhs = rhs;
                rhs = b;
            }
        }
        if (lhs->kind == AST_VAR) {
            cc_ast_t *a = cc_new_ast(p, AST_ASSIGN);
            if (a) { a->sym_id = lhs->sym_id; a->rhs = rhs; }
            return a;
        }
        if (lhs->kind == AST_INDEX) {
            cc_ast_t *a = cc_new_ast(p, AST_IDX_ASSIGN);
            if (a) { a->sym_id = lhs->sym_id; a->lhs = lhs->lhs; a->rhs = rhs; }
            return a;
        }
    }
    return lhs;
}

static int cc_is_type(uint32_t k) {
    return (k == TK_INT || k == TK_LONG || k == TK_VOID);
}

static cc_ast_t *cc_parse_decl_list(cc_parser_t *p, int eat_semi) {
    cc_next(p);
    while (cc_peek(p)->kind == TK_STAR) cc_next(p);
    cc_ast_t *head = (cc_ast_t *)0, *tail = (cc_ast_t *)0;
    do {
        while (cc_peek(p)->kind == TK_STAR) cc_next(p);
        cc_tok_t *id = cc_next(p);
        cc_ast_t *d = cc_new_ast(p, AST_DECL);
        if (!d) break;
        d->sym_id = id->sym_id;
        if (cc_eat(p, TK_LBRACK)) {
            cc_tok_t *num = cc_next(p);
            d->arr_len = (num->val > 0 && num->val <= 256) ? (uint32_t)num->val : 8;
            cc_expect(p, TK_RBRACK);
        } else if (cc_eat(p, TK_ASSIGN)) {
            d->rhs = cc_parse_expr(p);
        }
        if (!head) head = tail = d;
        else { tail->next = d; tail = d; }
    } while (cc_eat(p, TK_COMMA));
    if (eat_semi) cc_expect(p, TK_SEMI);
    if (head && head->next) {
        cc_ast_t *blk = cc_new_ast(p, AST_BLOCK);
        if (blk) blk->body = head;
        return blk;
    }
    return head;
}

static cc_ast_t *cc_parse_block(cc_parser_t *p) {
    cc_expect(p, TK_LBRACE);
    cc_ast_t *blk = cc_new_ast(p, AST_BLOCK);
    cc_ast_t *head = (cc_ast_t *)0, *tail = (cc_ast_t *)0;
    while (!p->err && cc_peek(p)->kind != TK_RBRACE && cc_peek(p)->kind != TK_EOF) {
        cc_ast_t *st = cc_parse_stmt(p);
        if (st) {
            if (!head) head = tail = st;
            else { tail->next = st; tail = st; }
        }
    }
    cc_expect(p, TK_RBRACE);
    if (blk) blk->body = head;
    return blk;
}

static cc_ast_t *cc_parse_stmt(cc_parser_t *p) {
    uint32_t k = cc_peek(p)->kind;
    if (k == TK_LBRACE) return cc_parse_block(p);
    if (cc_is_type(k)) return cc_parse_decl_list(p, 1);
    if (k == TK_IF) {
        cc_next(p);
        cc_expect(p, TK_LPAREN);
        cc_ast_t *n = cc_new_ast(p, AST_IF);
        if (!n) return n;
        n->cond = cc_parse_expr(p);
        cc_expect(p, TK_RPAREN);
        n->body = cc_parse_stmt(p);
        if (cc_eat(p, TK_ELSE)) n->els = cc_parse_stmt(p);
        return n;
    }
    if (k == TK_WHILE) {
        cc_next(p);
        cc_expect(p, TK_LPAREN);
        cc_ast_t *n = cc_new_ast(p, AST_WHILE);
        if (!n) return n;
        n->cond = cc_parse_expr(p);
        cc_expect(p, TK_RPAREN);
        n->body = cc_parse_stmt(p);
        return n;
    }
    if (k == TK_FOR) {
        cc_next(p);
        cc_expect(p, TK_LPAREN);
        cc_ast_t *n = cc_new_ast(p, AST_FOR);
        if (!n) return n;
        if (!cc_eat(p, TK_SEMI)) {
            if (cc_is_type(cc_peek(p)->kind)) n->init = cc_parse_decl_list(p, 1);
            else { n->init = cc_parse_expr(p); cc_expect(p, TK_SEMI); }
        }
        if (!cc_eat(p, TK_SEMI)) {
            n->cond = cc_parse_expr(p);
            cc_expect(p, TK_SEMI);
        }
        if (!cc_eat(p, TK_RPAREN)) {
            n->step = cc_parse_expr(p);
            cc_expect(p, TK_RPAREN);
        }
        n->body = cc_parse_stmt(p);
        return n;
    }
    if (k == TK_RETURN) {
        cc_next(p);
        cc_ast_t *n = cc_new_ast(p, AST_RETURN);
        if (n && !cc_eat(p, TK_SEMI)) {
            n->lhs = cc_parse_expr(p);
            cc_expect(p, TK_SEMI);
        }
        return n;
    }
    if (cc_eat(p, TK_SEMI)) return cc_new_ast(p, AST_BLOCK);
    cc_ast_t *e = cc_parse_expr(p);
    cc_expect(p, TK_SEMI);
    cc_ast_t *st = cc_new_ast(p, AST_EXPR_STMT);
    if (st) st->lhs = e;
    return st;
}

static cc_ast_t *cc_parse_tu(cc_parser_t *p) {
    cc_ast_t *head = (cc_ast_t *)0, *tail = (cc_ast_t *)0;
    while (!p->err && cc_peek(p)->kind != TK_EOF) {
        if (!cc_is_type(cc_peek(p)->kind)) { p->err = 1; break; }
        cc_next(p);
        while (cc_peek(p)->kind == TK_STAR) cc_next(p);
        cc_tok_t *fn_id = cc_next(p);
        cc_expect(p, TK_LPAREN);
        cc_ast_t *fn = cc_new_ast(p, AST_FUNC);
        if (!fn) break;
        fn->sym_id = fn_id->sym_id;
        if (!cc_eat(p, TK_RPAREN)) {
            if (cc_peek(p)->kind == TK_VOID && p->pos + 1 < p->n_toks && p->toks[p->pos + 1].kind == TK_RPAREN) {
                cc_next(p);
                cc_next(p);
            } else {
                do {
                    if (cc_is_type(cc_peek(p)->kind)) cc_next(p);
                    while (cc_peek(p)->kind == TK_STAR) cc_next(p);
                    cc_tok_t *pid = cc_next(p);
                    if (fn->n_params < 6) fn->params[fn->n_params++] = pid->sym_id;
                } while (cc_eat(p, TK_COMMA));
                cc_expect(p, TK_RPAREN);
            }
        }
        fn->body = cc_parse_block(p);
        if (!head) head = tail = fn;
        else { tail->next = fn; tail = fn; }
    }
    return head;
}

/* ---------------- CFG / SSA Intermediate Representation ---------------- */
enum {
    IR_NOP = 0,
    IR_CONST,
    IR_PARAM,
    IR_ALLOCA,
    IR_LOAD_SLOT,
    IR_STORE_SLOT,
    IR_LOAD_ARR,
    IR_STORE_ARR,
    IR_ADD,
    IR_SUB,
    IR_MUL,
    IR_DIV,
    IR_MOD,
    IR_AND,
    IR_OR,
    IR_XOR,
    IR_SHL,
    IR_SHR,
    IR_CMP_EQ,
    IR_CMP_NE,
    IR_CMP_LT,
    IR_CMP_LE,
    IR_CMP_GT,
    IR_CMP_GE,
    IR_NEG,
    IR_NOT,
    IR_CALL,
    IR_JMP,
    IR_BR,
    IR_RET
};

typedef struct {
    uint16_t op;
    uint16_t dst;
    uint16_t a;
    uint16_t b;
    uint32_t aux;
    long imm;
} cc_ins_t;

#define CC_MAX_LOCALS 64
#define CC_MAX_BBS    96
#define CC_MAX_INS    1024
#define CC_MAX_VREGS  512
#define CC_VREG_WORDS (CC_MAX_VREGS / 64)

typedef struct {
    uint32_t id;
    uint32_t first_ins;
    uint32_t n_ins;
    uint32_t succ[2];
    uint32_t n_succ;
    uint64_t live_in[CC_VREG_WORDS];
    uint64_t live_out[CC_VREG_WORDS];
    uint64_t use_bits[CC_VREG_WORDS];
    uint64_t def_bits[CC_VREG_WORDS];
} cc_bb_t;

typedef struct {
    cc_arena_t *arena;
    uint32_t fn_sym;
    uint32_t local_sym[CC_MAX_LOCALS];
    int32_t local_off[CC_MAX_LOCALS];
    uint32_t n_locals;
    int32_t frame_bytes;
    cc_bb_t bbs[CC_MAX_BBS];
    uint32_t n_bbs;
    uint32_t cur_bb;
    cc_ins_t ins[CC_MAX_INS];
    uint32_t n_ins;
    uint16_t next_vreg;
} cc_irfn_t;

static uint32_t cc_new_bb(cc_irfn_t *f) {
    if (f->n_bbs >= CC_MAX_BBS) return f->n_bbs - 1;
    uint32_t id = f->n_bbs++;
    f->bbs[id].id = id;
    f->bbs[id].first_ins = f->n_ins;
    f->bbs[id].n_ins = 0;
    return id;
}

static void cc_switch_bb(cc_irfn_t *f, uint32_t bb) {
    f->cur_bb = bb;
    f->bbs[bb].first_ins = f->n_ins;
    f->bbs[bb].n_ins = 0;
}

static uint16_t cc_new_vreg(cc_irfn_t *f) {
    if (f->next_vreg + 1 >= CC_MAX_VREGS) return CC_MAX_VREGS - 1;
    return ++f->next_vreg;
}

static uint32_t cc_emit_ir(cc_irfn_t *f, uint16_t op, uint16_t dst, uint16_t a, uint16_t b, long imm, uint32_t aux) {
    if (f->n_ins >= CC_MAX_INS) return f->n_ins - 1;
    uint32_t idx = f->n_ins++;
    cc_ins_t *in = &f->ins[idx];
    in->op = op; in->dst = dst; in->a = a; in->b = b; in->imm = imm; in->aux = aux;
    f->bbs[f->cur_bb].n_ins++;
    return idx;
}

static uint32_t cc_find_or_add_local(cc_irfn_t *f, uint32_t sym, uint32_t slots) {
    for (uint32_t i = 0; i < f->n_locals; i++) {
        if (f->local_sym[i] == sym) return i;
    }
    if (f->n_locals >= CC_MAX_LOCALS) return 0;
    uint32_t id = f->n_locals++;
    f->local_sym[id] = sym;
    f->frame_bytes += (int32_t)(slots * 8);
    f->local_off[id] = -f->frame_bytes;
    return id;
}

static uint16_t cc_lower_expr(cc_irfn_t *f, cc_ast_t *e) {
    if (!e) {
        uint16_t r = cc_new_vreg(f);
        cc_emit_ir(f, IR_CONST, r, 0, 0, 0, 0);
        return r;
    }
    switch (e->kind) {
        case AST_NUM: {
            uint16_t r = cc_new_vreg(f);
            cc_emit_ir(f, IR_CONST, r, 0, 0, e->val, 0);
            return r;
        }
        case AST_VAR: {
            uint32_t slot = cc_find_or_add_local(f, e->sym_id, 1);
            uint16_t r = cc_new_vreg(f);
            cc_emit_ir(f, IR_LOAD_SLOT, r, 0, 0, f->local_off[slot], slot);
            return r;
        }
        case AST_INDEX: {
            uint32_t slot = cc_find_or_add_local(f, e->sym_id, 8);
            uint16_t ix = cc_lower_expr(f, e->lhs);
            uint16_t r = cc_new_vreg(f);
            cc_emit_ir(f, IR_LOAD_ARR, r, ix, 0, f->local_off[slot], slot);
            return r;
        }
        case AST_ASSIGN: {
            uint32_t slot = cc_find_or_add_local(f, e->sym_id, 1);
            uint16_t v = cc_lower_expr(f, e->rhs);
            cc_emit_ir(f, IR_STORE_SLOT, 0, v, 0, f->local_off[slot], slot);
            return v;
        }
        case AST_IDX_ASSIGN: {
            uint32_t slot = cc_find_or_add_local(f, e->sym_id, 8);
            uint16_t ix = cc_lower_expr(f, e->lhs);
            uint16_t v = cc_lower_expr(f, e->rhs);
            cc_emit_ir(f, IR_STORE_ARR, 0, ix, v, f->local_off[slot], slot);
            return v;
        }
        case AST_UNARY: {
            uint16_t a = cc_lower_expr(f, e->lhs);
            uint16_t r = cc_new_vreg(f);
            if (e->op == TK_MINUS) cc_emit_ir(f, IR_NEG, r, a, 0, 0, 0);
            else if (e->op == TK_TILDE) cc_emit_ir(f, IR_NOT, r, a, 0, 0, 0);
            else {
                uint16_t z = cc_new_vreg(f);
                cc_emit_ir(f, IR_CONST, z, 0, 0, 0, 0);
                cc_emit_ir(f, IR_CMP_EQ, r, a, z, 0, 0);
            }
            return r;
        }
        case AST_BINOP: {
            uint16_t a = cc_lower_expr(f, e->lhs);
            uint16_t b = cc_lower_expr(f, e->rhs);
            uint16_t r = cc_new_vreg(f);
            uint16_t op = IR_ADD;
            switch (e->op) {
                case TK_PLUS:  op = IR_ADD; break;
                case TK_MINUS: op = IR_SUB; break;
                case TK_STAR:  op = IR_MUL; break;
                case TK_SLASH: op = IR_DIV; break;
                case TK_MOD:   op = IR_MOD; break;
                case TK_AMP:   case TK_LAND: op = IR_AND; break;
                case TK_PIPE:  case TK_LOR:  op = IR_OR;  break;
                case TK_CARET: op = IR_XOR; break;
                case TK_SHL:   op = IR_SHL; break;
                case TK_SHR:   op = IR_SHR; break;
                case TK_EQ:    op = IR_CMP_EQ; break;
                case TK_NE:    op = IR_CMP_NE; break;
                case TK_LT:    op = IR_CMP_LT; break;
                case TK_LE:    op = IR_CMP_LE; break;
                case TK_GT:    op = IR_CMP_GT; break;
                case TK_GE:    op = IR_CMP_GE; break;
                default:       op = IR_ADD; break;
            }
            cc_emit_ir(f, op, r, a, b, 0, 0);
            return r;
        }
        case AST_CALL: {
            uint16_t arg_v[6] = {0, 0, 0, 0, 0, 0};
            for (uint32_t i = 0; i < e->n_args && i < 6; i++) {
                arg_v[i] = cc_lower_expr(f, e->args[i]);
            }
            uint16_t r = cc_new_vreg(f);
            cc_emit_ir(f, IR_CALL, r, arg_v[0], arg_v[1], (long)arg_v[2] | ((long)arg_v[3] << 16), e->sym_id);
            return r;
        }
        default: {
            uint16_t r = cc_new_vreg(f);
            cc_emit_ir(f, IR_CONST, r, 0, 0, 0, 0);
            return r;
        }
    }
}

static void cc_add_edge(cc_irfn_t *f, uint32_t from, uint32_t to) {
    cc_bb_t *b = &f->bbs[from];
    if (b->n_succ < 2) b->succ[b->n_succ++] = to;
}

static void cc_lower_stmt(cc_irfn_t *f, cc_ast_t *s) {
    if (!s) return;
    switch (s->kind) {
        case AST_BLOCK:
            for (cc_ast_t *it = s->body; it; it = it->next) cc_lower_stmt(f, it);
            break;
        case AST_DECL: {
            uint32_t slots = (s->arr_len > 0) ? s->arr_len : 1;
            uint32_t slot = cc_find_or_add_local(f, s->sym_id, slots);
            if (s->rhs) {
                uint16_t v = cc_lower_expr(f, s->rhs);
                cc_emit_ir(f, IR_STORE_SLOT, 0, v, 0, f->local_off[slot], slot);
            }
            break;
        }
        case AST_EXPR_STMT:
            (void)cc_lower_expr(f, s->lhs);
            break;
        case AST_RETURN: {
            uint16_t v = s->lhs ? cc_lower_expr(f, s->lhs) : 0;
            cc_emit_ir(f, IR_RET, 0, v, 0, 0, 0);
            break;
        }
        case AST_IF: {
            uint16_t cv = cc_lower_expr(f, s->cond);
            uint32_t b_cur = f->cur_bb;
            uint32_t b_then = cc_new_bb(f);
            uint32_t b_else = s->els ? cc_new_bb(f) : 0;
            uint32_t b_end = cc_new_bb(f);
            uint32_t false_tgt = s->els ? b_else : b_end;
            cc_emit_ir(f, IR_BR, 0, cv, 0, (long)b_then, false_tgt);
            cc_add_edge(f, b_cur, b_then);
            cc_add_edge(f, b_cur, false_tgt);

            cc_switch_bb(f, b_then);
            cc_lower_stmt(f, s->body);
            uint32_t b_then_end = f->cur_bb;
            cc_emit_ir(f, IR_JMP, 0, 0, 0, (long)b_end, 0);
            cc_add_edge(f, b_then_end, b_end);

            if (s->els) {
                cc_switch_bb(f, b_else);
                cc_lower_stmt(f, s->els);
                uint32_t b_else_end = f->cur_bb;
                cc_emit_ir(f, IR_JMP, 0, 0, 0, (long)b_end, 0);
                cc_add_edge(f, b_else_end, b_end);
            }
            cc_switch_bb(f, b_end);
            break;
        }
        case AST_WHILE: {
            uint32_t b_prev = f->cur_bb;
            uint32_t b_cond = cc_new_bb(f);
            uint32_t b_body = cc_new_bb(f);
            uint32_t b_end = cc_new_bb(f);
            cc_emit_ir(f, IR_JMP, 0, 0, 0, (long)b_cond, 0);
            cc_add_edge(f, b_prev, b_cond);

            cc_switch_bb(f, b_cond);
            uint16_t cv = cc_lower_expr(f, s->cond);
            uint32_t b_c_end = f->cur_bb;
            cc_emit_ir(f, IR_BR, 0, cv, 0, (long)b_body, b_end);
            cc_add_edge(f, b_c_end, b_body);
            cc_add_edge(f, b_c_end, b_end);

            cc_switch_bb(f, b_body);
            cc_lower_stmt(f, s->body);
            uint32_t b_b_end = f->cur_bb;
            cc_emit_ir(f, IR_JMP, 0, 0, 0, (long)b_cond, 0);
            cc_add_edge(f, b_b_end, b_cond);

            cc_switch_bb(f, b_end);
            break;
        }
        case AST_FOR: {
            if (s->init) {
                if (s->init->kind == AST_DECL || s->init->kind == AST_BLOCK) cc_lower_stmt(f, s->init);
                else (void)cc_lower_expr(f, s->init);
            }
            uint32_t b_prev = f->cur_bb;
            uint32_t b_cond = cc_new_bb(f);
            uint32_t b_body = cc_new_bb(f);
            uint32_t b_end = cc_new_bb(f);
            cc_emit_ir(f, IR_JMP, 0, 0, 0, (long)b_cond, 0);
            cc_add_edge(f, b_prev, b_cond);

            cc_switch_bb(f, b_cond);
            uint16_t cv = s->cond ? cc_lower_expr(f, s->cond) : cc_lower_expr(f, (cc_ast_t *)0);
            if (!s->cond) f->ins[f->n_ins - 1].imm = 1;
            uint32_t b_c_end = f->cur_bb;
            cc_emit_ir(f, IR_BR, 0, cv, 0, (long)b_body, b_end);
            cc_add_edge(f, b_c_end, b_body);
            cc_add_edge(f, b_c_end, b_end);

            cc_switch_bb(f, b_body);
            cc_lower_stmt(f, s->body);
            if (s->step) (void)cc_lower_expr(f, s->step);
            uint32_t b_b_end = f->cur_bb;
            cc_emit_ir(f, IR_JMP, 0, 0, 0, (long)b_cond, 0);
            cc_add_edge(f, b_b_end, b_cond);

            cc_switch_bb(f, b_end);
            break;
        }
        default:
            break;
    }
}

/* ---------------- 3 SSA Middle-End Optimization Passes ---------------- */
static void cc_opt_passes(cc_irfn_t *f) {
    uint8_t is_const[CC_MAX_VREGS];
    long cval[CC_MAX_VREGS];
    uint16_t copy_of[CC_MAX_VREGS];
    for (uint32_t i = 0; i < CC_MAX_VREGS; i++) {
        is_const[i] = 0;
        cval[i] = 0;
        copy_of[i] = (uint16_t)i;
    }

    /* Pass 1 & 2: Sparse Constant Folding, Strength Reduction & Local Hash-GVN/CSE */
    struct { uint64_t key; uint16_t vreg; } cse_tab[128];

    for (uint32_t b = 0; b < f->n_bbs; b++) {
        for (int k = 0; k < 128; k++) { cse_tab[k].key = 0; cse_tab[k].vreg = 0; }
        uint32_t st = f->bbs[b].first_ins;
        uint32_t ed = st + f->bbs[b].n_ins;
        for (uint32_t i = st; i < ed; i++) {
            cc_ins_t *in = &f->ins[i];
            if (in->a && in->a < CC_MAX_VREGS) in->a = copy_of[in->a];
            if (in->b && in->b < CC_MAX_VREGS) in->b = copy_of[in->b];
            if (in->op == IR_CALL) {
                uint16_t c2 = (uint16_t)(in->imm & 0xFFFF);
                uint16_t c3 = (uint16_t)((in->imm >> 16) & 0xFFFF);
                if (c2 && c2 < CC_MAX_VREGS) c2 = copy_of[c2];
                if (c3 && c3 < CC_MAX_VREGS) c3 = copy_of[c3];
                in->imm = (long)c2 | ((long)c3 << 16);
            }

            if (in->op == IR_CONST && in->dst < CC_MAX_VREGS) {
                is_const[in->dst] = 1;
                cval[in->dst] = in->imm;
                continue;
            }
            if (in->op >= IR_ADD && in->op <= IR_CMP_GE && in->dst < CC_MAX_VREGS) {
                if (in->b != 0 && is_const[in->a] && is_const[in->b]) {
                    long va = cval[in->a], vb = cval[in->b], vr = 0;
                    unsigned long ua = (unsigned long)va, ub = (unsigned long)vb;
                    unsigned long sh_mask = (unsigned long)(sizeof(long) * 8U - 1U);
                    long lmin = -__LONG_MAX__ - 1L;
                    int foldable = 1;
                    switch (in->op) {
                        case IR_ADD: vr = (long)(ua + ub); break;
                        case IR_SUB: vr = (long)(ua - ub); break;
                        case IR_MUL: vr = (long)(ua * ub); break;
                        case IR_DIV:
                            if (vb != 0 && !(va == lmin && vb == -1L)) vr = va / vb;
                            else foldable = 0;
                            break;
                        case IR_MOD:
                            if (vb != 0 && !(va == lmin && vb == -1L)) vr = va % vb;
                            else foldable = 0;
                            break;
                        case IR_AND: vr = (long)(ua & ub); break;
                        case IR_OR:  vr = (long)(ua | ub); break;
                        case IR_XOR: vr = (long)(ua ^ ub); break;
                        case IR_SHL: vr = (long)(ua << (ub & sh_mask)); break;
                        case IR_SHR: vr = (va >= 0) ? (long)(ua >> (ub & sh_mask)) : (long)(~((~ua) >> (ub & sh_mask))); break;
                        case IR_CMP_EQ: vr = (va == vb); break;
                        case IR_CMP_NE: vr = (va != vb); break;
                        case IR_CMP_LT: vr = (va < vb); break;
                        case IR_CMP_LE: vr = (va <= vb); break;
                        case IR_CMP_GT: vr = (va > vb); break;
                        case IR_CMP_GE: vr = (va >= vb); break;
                        default: foldable = 0; break;
                    }
                    if (foldable) {
                        in->op = IR_CONST; in->a = 0; in->b = 0; in->imm = vr;
                        is_const[in->dst] = 1; cval[in->dst] = vr;
                        continue;
                    }
                }
                /* Algebraic identity & strength reduction: x * 2^k -> x << k, x + 0 -> x */
                if (in->op == IR_ADD && in->b != 0 && is_const[in->b] && cval[in->b] == 0) {
                    copy_of[in->dst] = in->a;
                    continue;
                }
                if (in->op == IR_MUL && in->b != 0 && is_const[in->b] && cval[in->b] > 0 && (cval[in->b] & (cval[in->b] - 1)) == 0) {
                    long sh = 0, tmp = cval[in->b];
                    while (tmp > 1) { tmp >>= 1; sh++; }
                    in->op = IR_SHL;
                    in->b = 0;
                    in->imm = sh;
                }
                /* Local Hash Value-Numbering (CSE) */
                uint64_t rhs_tag = (in->b != 0) ? (uint64_t)in->b : (((uint64_t)(in->imm & 0xFFFF) << 8) | 0x800000ULL);
                uint64_t key = ((uint64_t)in->op << 48) | ((uint64_t)in->a << 24) | rhs_tag | (1ULL << 62);
                uint32_t h = (uint32_t)((key * 11400714819323198485ULL) >> 57);
                if (cse_tab[h].key == key && cse_tab[h].vreg > 0) {
                    copy_of[in->dst] = cse_tab[h].vreg;
                } else {
                    cse_tab[h].key = key;
                    cse_tab[h].vreg = in->dst;
                }
            }
        }
    }

    /* Pass 3: Backward Bitset Dataflow Liveness Analysis & Dead-Code Elimination */
    for (uint32_t b = 0; b < f->n_bbs; b++) {
        cc_bb_t *bb = &f->bbs[b];
        for (int w = 0; w < CC_VREG_WORDS; w++) {
            bb->use_bits[w] = 0; bb->def_bits[w] = 0;
            bb->live_in[w] = 0;  bb->live_out[w] = 0;
        }
        uint32_t st = bb->first_ins, ed = st + bb->n_ins;
        for (uint32_t i = st; i < ed; i++) {
            cc_ins_t *in = &f->ins[i];
            uint16_t ulist[4] = { in->a, in->b, (uint16_t)(in->op == IR_CALL ? (in->imm & 0xFFFF) : 0),
                                  (uint16_t)(in->op == IR_CALL ? ((in->imm >> 16) & 0xFFFF) : 0) };
            for (int k = 0; k < 4; k++) {
                uint16_t u = ulist[k];
                if (u > 0 && u < CC_MAX_VREGS) {
                    uint32_t w = u >> 6, bit = u & 63;
                    if (!(bb->def_bits[w] & (1ULL << bit))) bb->use_bits[w] |= (1ULL << bit);
                }
            }
            if (in->dst > 0 && in->dst < CC_MAX_VREGS) {
                bb->def_bits[in->dst >> 6] |= (1ULL << (in->dst & 63));
            }
        }
    }

    int changed = 1, iter = 0;
    while (changed && iter++ < 24) {
        changed = 0;
        for (int b = (int)f->n_bbs - 1; b >= 0; b--) {
            cc_bb_t *bb = &f->bbs[b];
            uint64_t out_n[CC_VREG_WORDS];
            for (int w = 0; w < CC_VREG_WORDS; w++) out_n[w] = 0;
            for (uint32_t s = 0; s < bb->n_succ; s++) {
                cc_bb_t *sb = &f->bbs[bb->succ[s]];
                for (int w = 0; w < CC_VREG_WORDS; w++) out_n[w] |= sb->live_in[w];
            }
            for (int w = 0; w < CC_VREG_WORDS; w++) {
                uint64_t in_n = bb->use_bits[w] | (out_n[w] & ~bb->def_bits[w]);
                if (in_n != bb->live_in[w] || out_n[w] != bb->live_out[w]) {
                    bb->live_in[w] = in_n;
                    bb->live_out[w] = out_n[w];
                    changed = 1;
                }
            }
        }
    }

    /* Sweep pure dead definitions within each block backward */
    for (uint32_t b = 0; b < f->n_bbs; b++) {
        cc_bb_t *bb = &f->bbs[b];
        uint64_t live[CC_VREG_WORDS];
        for (int w = 0; w < CC_VREG_WORDS; w++) live[w] = bb->live_out[w];
        uint32_t st = bb->first_ins, ed = st + bb->n_ins;
        for (int i = (int)ed - 1; i >= (int)st; i--) {
            cc_ins_t *in = &f->ins[i];
            int is_pure = (in->op == IR_CONST || (in->op >= IR_LOAD_SLOT && in->op <= IR_NOT &&
                           in->op != IR_STORE_SLOT && in->op != IR_STORE_ARR));
            if (is_pure && in->dst > 0 && in->dst < CC_MAX_VREGS) {
                uint32_t w = in->dst >> 6, bit = in->dst & 63;
                if (!(live[w] & (1ULL << bit))) {
                    in->op = IR_NOP;
                    continue;
                }
                live[w] &= ~(1ULL << bit);
            }
            uint16_t ulist[4] = { in->a, in->b, (uint16_t)(in->op == IR_CALL ? (in->imm & 0xFFFF) : 0),
                                  (uint16_t)(in->op == IR_CALL ? ((in->imm >> 16) & 0xFFFF) : 0) };
            for (int k = 0; k < 4; k++) {
                uint16_t u = ulist[k];
                if (u > 0 && u < CC_MAX_VREGS) live[u >> 6] |= (1ULL << (u & 63));
            }
        }
    }
}

/* ------ Linear-Scan Register Allocator & amd64_sysv Machine Codegen ------ */
#define CC_PHYS_REGS 10
/* Allocatable amd64 GPR encoding: rcx(1), rdx(2), rsi(6), rdi(7), r8(8)..r13(13) (rax=0, r14=14 reserved as scratch) */
static const uint8_t cc_phys_enc[CC_PHYS_REGS] = { 1, 2, 6, 7, 8, 9, 10, 11, 12, 13 };

typedef struct {
    uint16_t vreg;
    uint16_t start;
    uint16_t end;
    int16_t phys;       /* >=0: index into cc_phys_enc, -1: spilled */
    int32_t spill_off;
} cc_iv_t;

typedef struct {
    unsigned char *buf;
    size_t cap;
    size_t len;
} cc_code_t;

static inline void cc_put1(cc_code_t *c, unsigned char b) {
    if (c->len < c->cap) c->buf[c->len++] = b;
}
static inline void cc_put4(cc_code_t *c, uint32_t v) {
    cc_put1(c, (unsigned char)(v & 0xFF));
    cc_put1(c, (unsigned char)((v >> 8) & 0xFF));
    cc_put1(c, (unsigned char)((v >> 16) & 0xFF));
    cc_put1(c, (unsigned char)((v >> 24) & 0xFF));
}
static void cc_emit_rex_rr(cc_code_t *c, uint8_t reg, uint8_t rm) {
    uint8_t rex = 0x48 | ((reg >= 8) ? 0x04 : 0) | ((rm >= 8) ? 0x01 : 0);
    cc_put1(c, rex);
}
static void cc_emit_mov_rr(cc_code_t *c, uint8_t dst, uint8_t src) {
    if (dst == src) return;
    cc_emit_rex_rr(c, src, dst);
    cc_put1(c, 0x89);
    cc_put1(c, (uint8_t)(0xC0 | ((src & 7) << 3) | (dst & 7)));
}
static void cc_emit_ld_rbp(cc_code_t *c, uint8_t dst, int32_t disp) {
    cc_emit_rex_rr(c, dst, 5 /* rbp */);
    cc_put1(c, 0x8B);
    cc_put1(c, (uint8_t)(0x85 | ((dst & 7) << 3)));
    cc_put4(c, (uint32_t)disp);
}
static void cc_emit_st_rbp(cc_code_t *c, uint8_t src, int32_t disp) {
    cc_emit_rex_rr(c, src, 5 /* rbp */);
    cc_put1(c, 0x89);
    cc_put1(c, (uint8_t)(0x85 | ((src & 7) << 3)));
    cc_put4(c, (uint32_t)disp);
}

static void cc_regalloc_and_codegen(cc_irfn_t *f, cc_code_t *code) {
    uint16_t first_d[CC_MAX_VREGS], last_u[CC_MAX_VREGS];
    int16_t v_phys[CC_MAX_VREGS];
    int32_t v_spill[CC_MAX_VREGS];
    for (uint32_t v = 0; v < CC_MAX_VREGS; v++) {
        first_d[v] = 0xFFFF; last_u[v] = 0; v_phys[v] = -1; v_spill[v] = 0;
    }
    for (uint32_t i = 0; i < f->n_ins; i++) {
        cc_ins_t *in = &f->ins[i];
        if (in->op == IR_NOP) continue;
        if (in->dst > 0 && in->dst < CC_MAX_VREGS) {
            if ((uint16_t)i < first_d[in->dst]) first_d[in->dst] = (uint16_t)i;
            if ((uint16_t)i > last_u[in->dst]) last_u[in->dst] = (uint16_t)i;
        }
        if (in->a > 0 && in->a < CC_MAX_VREGS) {
            if (first_d[in->a] == 0xFFFF) first_d[in->a] = 0;
            if ((uint16_t)i > last_u[in->a]) last_u[in->a] = (uint16_t)i;
        }
        if (in->b > 0 && in->b < CC_MAX_VREGS) {
            if (first_d[in->b] == 0xFFFF) first_d[in->b] = 0;
            if ((uint16_t)i > last_u[in->b]) last_u[in->b] = (uint16_t)i;
        }
        if (in->op == IR_CALL) {
            uint16_t c2 = (uint16_t)(in->imm & 0xFFFF);
            uint16_t c3 = (uint16_t)((in->imm >> 16) & 0xFFFF);
            if (c2 > 0 && c2 < CC_MAX_VREGS) {
                if (first_d[c2] == 0xFFFF) first_d[c2] = 0;
                if ((uint16_t)i > last_u[c2]) last_u[c2] = (uint16_t)i;
            }
            if (c3 > 0 && c3 < CC_MAX_VREGS) {
                if (first_d[c3] == 0xFFFF) first_d[c3] = 0;
                if ((uint16_t)i > last_u[c3]) last_u[c3] = (uint16_t)i;
            }
        }
    }

    cc_iv_t ivs[CC_MAX_VREGS];
    uint32_t n_iv = 0;
    for (uint16_t v = 1; v <= f->next_vreg && v < CC_MAX_VREGS; v++) {
        if (first_d[v] != 0xFFFF) {
            ivs[n_iv].vreg = v;
            ivs[n_iv].start = first_d[v];
            ivs[n_iv].end = last_u[v];
            ivs[n_iv].phys = -1;
            ivs[n_iv].spill_off = 0;
            n_iv++;
        }
    }
    /* Sort intervals by start point */
    for (uint32_t i = 1; i < n_iv; i++) {
        cc_iv_t key = ivs[i];
        uint32_t j = i;
        while (j > 0 && ivs[j - 1].start > key.start) {
            ivs[j] = ivs[j - 1];
            j--;
        }
        ivs[j] = key;
    }

    /* Poletto & Sarkar Linear-Scan Register Allocation */
    uint32_t active[CC_PHYS_REGS];
    uint32_t n_act = 0;
    uint16_t free_mask = (1U << CC_PHYS_REGS) - 1U;
    for (uint32_t i = 0; i < n_iv; i++) {
        uint32_t w = 0;
        for (uint32_t k = 0; k < n_act; k++) {
            uint32_t idx = active[k];
            if (ivs[idx].end < ivs[i].start) {
                free_mask |= (uint16_t)(1U << ivs[idx].phys);
            } else {
                active[w++] = idx;
            }
        }
        n_act = w;
        if (free_mask != 0) {
            int r = 0;
            while (!(free_mask & (1U << r))) r++;
            free_mask &= (uint16_t)~(1U << r);
            ivs[i].phys = (int16_t)r;
            active[n_act++] = i;
        } else {
            /* Spill longest-lived interval */
            uint32_t max_k = 0;
            for (uint32_t k = 1; k < n_act; k++) {
                if (ivs[active[k]].end > ivs[active[max_k]].end) max_k = k;
            }
            uint32_t sp_idx = active[max_k];
            f->frame_bytes += 8;
            int32_t sp_off = -f->frame_bytes;
            if (ivs[sp_idx].end > ivs[i].end) {
                ivs[i].phys = ivs[sp_idx].phys;
                ivs[sp_idx].phys = -1;
                ivs[sp_idx].spill_off = sp_off;
                active[max_k] = i;
            } else {
                ivs[i].phys = -1;
                ivs[i].spill_off = sp_off;
            }
        }
    }
    for (uint32_t i = 0; i < n_iv; i++) {
        v_phys[ivs[i].vreg] = ivs[i].phys;
        v_spill[ivs[i].vreg] = ivs[i].spill_off;
    }

    int32_t aligned_frame = (f->frame_bytes + 15) & ~15;
    /* Emit amd64_sysv prologue: push rbp; mov rbp, rsp; sub rsp, aligned_frame */
    cc_put1(code, 0x55);
    cc_put1(code, 0x48); cc_put1(code, 0x89); cc_put1(code, 0xE5);
    cc_put1(code, 0x48); cc_put1(code, 0x81); cc_put1(code, 0xEC);
    cc_put4(code, (uint32_t)aligned_frame);

    uint32_t bb_ofs[CC_MAX_BBS];
    struct { uint32_t patch_pos; uint32_t target_bb; } fixups[CC_MAX_INS * 2];
    uint32_t n_fix = 0;

    for (uint32_t b = 0; b < f->n_bbs; b++) {
        bb_ofs[b] = (uint32_t)code->len;
        uint32_t st = f->bbs[b].first_ins, ed = st + f->bbs[b].n_ins;
        for (uint32_t i = st; i < ed; i++) {
            cc_ins_t *in = &f->ins[i];
            if (in->op == IR_NOP) continue;

            uint8_t ra = 0 /* rax */, rb = 14 /* r14 */;
            if (in->a > 0 && in->a < CC_MAX_VREGS) {
                if (v_phys[in->a] >= 0) cc_emit_mov_rr(code, ra, cc_phys_enc[v_phys[in->a]]);
                else cc_emit_ld_rbp(code, ra, v_spill[in->a]);
            }
            if (in->b > 0 && in->b < CC_MAX_VREGS) {
                if (v_phys[in->b] >= 0) cc_emit_mov_rr(code, rb, cc_phys_enc[v_phys[in->b]]);
                else cc_emit_ld_rbp(code, rb, v_spill[in->b]);
            }

            switch (in->op) {
                case IR_CONST:
                    cc_put1(code, 0x48); cc_put1(code, 0xC7); cc_put1(code, 0xC0);
                    cc_put4(code, (uint32_t)in->imm);
                    break;
                case IR_LOAD_SLOT:
                    cc_emit_ld_rbp(code, ra, (int32_t)in->imm);
                    break;
                case IR_STORE_SLOT:
                    cc_emit_st_rbp(code, ra, (int32_t)in->imm);
                    break;
                case IR_LOAD_ARR:
                    /* mov rax, [rbp + rax*8 + disp32] */
                    cc_put1(code, 0x48); cc_put1(code, 0x8B); cc_put1(code, 0x84); cc_put1(code, 0xC5);
                    cc_put4(code, (uint32_t)in->imm);
                    break;
                case IR_STORE_ARR:
                    /* mov [rbp + rax*8 + disp32], r14 */
                    cc_put1(code, 0x4C); cc_put1(code, 0x89); cc_put1(code, 0xB4); cc_put1(code, 0xC5);
                    cc_put4(code, (uint32_t)in->imm);
                    break;
                case IR_ADD:
                    cc_emit_rex_rr(code, rb, ra); cc_put1(code, 0x01); cc_put1(code, 0xF0); /* add rax, r14 */
                    break;
                case IR_SUB:
                    cc_emit_rex_rr(code, rb, ra); cc_put1(code, 0x29); cc_put1(code, 0xF0);
                    break;
                case IR_MUL:
                    cc_put1(code, 0x49); cc_put1(code, 0x0F); cc_put1(code, 0xAF); cc_put1(code, 0xC6);
                    break;
                case IR_AND:
                    cc_emit_rex_rr(code, rb, ra); cc_put1(code, 0x21); cc_put1(code, 0xF0);
                    break;
                case IR_OR:
                    cc_emit_rex_rr(code, rb, ra); cc_put1(code, 0x09); cc_put1(code, 0xF0);
                    break;
                case IR_XOR:
                    cc_emit_rex_rr(code, rb, ra); cc_put1(code, 0x31); cc_put1(code, 0xF0);
                    break;
                case IR_SHL:
                case IR_SHR:
                    if (in->b != 0) {
                        /* push rcx; mov rcx, r14; shl/sar rax, cl; pop rcx */
                        cc_put1(code, 0x51);
                        cc_put1(code, 0x4C); cc_put1(code, 0x89); cc_put1(code, 0xF1);
                        cc_put1(code, 0x48); cc_put1(code, 0xD3);
                        cc_put1(code, (in->op == IR_SHL) ? 0xE0 : 0xF8);
                        cc_put1(code, 0x59);
                    } else {
                        cc_put1(code, 0x48); cc_put1(code, 0xC1);
                        cc_put1(code, (in->op == IR_SHL) ? 0xE0 : 0xF8);
                        cc_put1(code, (uint8_t)(in->imm & 63));
                    }
                    break;
                case IR_DIV:
                case IR_MOD:
                    /* push rdx; cqo; idiv r14; (mov rax, rdx); pop rdx */
                    cc_put1(code, 0x52);
                    cc_put1(code, 0x48); cc_put1(code, 0x99);
                    cc_put1(code, 0x49); cc_put1(code, 0xF7); cc_put1(code, 0xFE);
                    if (in->op == IR_MOD) { cc_put1(code, 0x48); cc_put1(code, 0x89); cc_put1(code, 0xD0); }
                    cc_put1(code, 0x5A);
                    break;
                case IR_CMP_EQ: case IR_CMP_NE:
                case IR_CMP_LT: case IR_CMP_LE:
                case IR_CMP_GT: case IR_CMP_GE: {
                    cc_emit_rex_rr(code, rb, ra); cc_put1(code, 0x39); cc_put1(code, 0xF0);
                    uint8_t setcc = 0x94;
                    if (in->op == IR_CMP_NE) setcc = 0x95;
                    else if (in->op == IR_CMP_LT) setcc = 0x9C;
                    else if (in->op == IR_CMP_LE) setcc = 0x9E;
                    else if (in->op == IR_CMP_GT) setcc = 0x9F;
                    else if (in->op == IR_CMP_GE) setcc = 0x9D;
                    cc_put1(code, 0x0F); cc_put1(code, setcc); cc_put1(code, 0xC0);
                    cc_put1(code, 0x48); cc_put1(code, 0x0F); cc_put1(code, 0xB6); cc_put1(code, 0xC0);
                    break;
                }
                case IR_NEG:
                    cc_put1(code, 0x48); cc_put1(code, 0xF7); cc_put1(code, 0xD8);
                    break;
                case IR_NOT:
                    cc_put1(code, 0x48); cc_put1(code, 0xF7); cc_put1(code, 0xD0);
                    break;
                case IR_CALL:
                    cc_put1(code, 0xE8); cc_put4(code, 0);
                    break;
                case IR_JMP:
                    cc_put1(code, 0xE9);
                    if (n_fix < CC_MAX_INS * 2) {
                        fixups[n_fix].patch_pos = (uint32_t)code->len;
                        fixups[n_fix].target_bb = (uint32_t)in->imm;
                        n_fix++;
                    }
                    cc_put4(code, 0);
                    break;
                case IR_BR:
                    /* test rax, rax; jnz then_bb; jmp else_bb */
                    cc_put1(code, 0x48); cc_put1(code, 0x85); cc_put1(code, 0xC0);
                    cc_put1(code, 0x0F); cc_put1(code, 0x85);
                    if (n_fix < CC_MAX_INS * 2) {
                        fixups[n_fix].patch_pos = (uint32_t)code->len;
                        fixups[n_fix].target_bb = (uint32_t)in->imm;
                        n_fix++;
                    }
                    cc_put4(code, 0);
                    cc_put1(code, 0xE9);
                    if (n_fix < CC_MAX_INS * 2) {
                        fixups[n_fix].patch_pos = (uint32_t)code->len;
                        fixups[n_fix].target_bb = in->aux;
                        n_fix++;
                    }
                    cc_put4(code, 0);
                    break;
                case IR_RET:
                    cc_put1(code, 0xC9); /* leave */
                    cc_put1(code, 0xC3); /* ret */
                    break;
                default:
                    break;
            }

            if (in->dst > 0 && in->dst < CC_MAX_VREGS) {
                if (v_phys[in->dst] >= 0) cc_emit_mov_rr(code, cc_phys_enc[v_phys[in->dst]], ra);
                else cc_emit_st_rbp(code, ra, v_spill[in->dst]);
            }
        }
    }
    cc_put1(code, 0xC9);
    cc_put1(code, 0xC3);

    /* Backpatch all branch rel32 displacements */
    for (uint32_t k = 0; k < n_fix; k++) {
        uint32_t pos = fixups[k].patch_pos;
        uint32_t tgt = (fixups[k].target_bb < f->n_bbs) ? bb_ofs[fixups[k].target_bb] : (uint32_t)code->len;
        uint32_t rel = tgt - (pos + 4U);
        if (pos + 4 <= code->cap) {
            code->buf[pos + 0] = (unsigned char)(rel & 0xFF);
            code->buf[pos + 1] = (unsigned char)((rel >> 8) & 0xFF);
            code->buf[pos + 2] = (unsigned char)((rel >> 16) & 0xFF);
            code->buf[pos + 3] = (unsigned char)((rel >> 24) & 0xFF);
        }
    }
}

/* Compile an entire C translation unit inside an isolated arena buffer -> returns machine code checksum */
static uint64_t cc_compile_unit(const char *src, size_t src_len, void *arena_buf, size_t arena_cap, size_t *out_code_bytes) {
    cc_arena_t arena;
    cc_arena_init(&arena, arena_buf, arena_cap);

    cc_lex_t lx;
    for (size_t z = 0; z < sizeof(lx); z++) ((unsigned char *)&lx)[z] = 0;
    lx.arena = &arena;
    lx.src = src;
    lx.len = src_len;
    lx.max_toks = 4096;
    lx.toks = (cc_tok_t *)cc_alloc_raw(&arena, sizeof(cc_tok_t) * lx.max_toks);
    if (!lx.toks || cc_tokenize(&lx) != 0) return 0;

    cc_parser_t ps;
    ps.arena = &arena;
    ps.toks = lx.toks;
    ps.pos = 0;
    ps.n_toks = lx.n_toks;
    ps.err = 0;
    cc_ast_t *tu = cc_parse_tu(&ps);
    if (ps.err || !tu) return 0;

    unsigned char *code_buf = (unsigned char *)cc_alloc_raw(&arena, 32768);
    cc_irfn_t *ir = (cc_irfn_t *)cc_alloc_raw(&arena, sizeof(cc_irfn_t));
    if (!code_buf || !ir) return 0;

    cc_code_t code;
    code.buf = code_buf;
    code.cap = 32768;
    code.len = 0;

    for (cc_ast_t *fn = tu; fn; fn = fn->next) {
        for (size_t z = 0; z < sizeof(*ir); z++) ((unsigned char *)ir)[z] = 0;
        ir->arena = &arena;
        ir->fn_sym = fn->sym_id;
        uint32_t entry = cc_new_bb(ir);
        cc_switch_bb(ir, entry);
        for (uint32_t p = 0; p < fn->n_params; p++) {
            uint32_t slot = cc_find_or_add_local(ir, fn->params[p], 1);
            uint16_t pv = cc_new_vreg(ir);
            cc_emit_ir(ir, IR_CONST, pv, 0, 0, (long)(p + 1), 0);
            cc_emit_ir(ir, IR_STORE_SLOT, 0, pv, 0, ir->local_off[slot], slot);
        }
        cc_lower_stmt(ir, fn->body);
        cc_opt_passes(ir);
        cc_regalloc_and_codegen(ir, &code);
    }

    if (out_code_bytes) *out_code_bytes = code.len;
    uint64_t h = 1469598103934665603ULL;
    for (size_t i = 0; i < code.len; i++) {
        h ^= code.buf[i];
        h *= 1099511628211ULL;
    }
    return h;
}

/* Synthesize a multi-function C11 benchmark module (deterministic, ~280 LOC per module) */
static size_t cc_generate_c_module(char *dst, size_t cap, uint32_t mod_id, uint32_t *out_lines) {
    size_t p = 0;
    uint32_t lines = 0;
    #define CC_AP_STR(lit) do { \
        const char *_s = (lit); \
        while (*_s && p + 1 < cap) { if (*_s == '\n') lines++; dst[p++] = *_s++; } \
    } while (0)
    #define CC_AP_U32(val) do { \
        char _nb[16]; int _ni = 0; uint32_t _v = (val); \
        if (_v == 0) _nb[_ni++] = '0'; \
        while (_v > 0) { _nb[_ni++] = (char)('0' + (_v % 10)); _v /= 10; } \
        while (_ni > 0 && p + 1 < cap) dst[p++] = _nb[--_ni]; \
    } while (0)

    for (uint32_t fn_i = 0; fn_i < 7; fn_i++) {
        uint32_t seed = mod_id * 17U + fn_i * 31U + 7U;
        CC_AP_STR("long sdp_kern_"); CC_AP_U32(mod_id); CC_AP_STR("_"); CC_AP_U32(fn_i);
        CC_AP_STR("(long a, long b, long c, long n) {\n");
        CC_AP_STR("    long tab[32];\n");
        CC_AP_STR("    long acc = a ^ (b + "); CC_AP_U32(seed * 13U); CC_AP_STR(");\n");
        CC_AP_STR("    long st0 = c + "); CC_AP_U32(seed * 29U + 3U); CC_AP_STR(", st1 = a - b;\n");
        CC_AP_STR("    for (long i = 0; i < 32; i++) {\n");
        CC_AP_STR("        long mix = (i * "); CC_AP_U32(4U + (fn_i & 3U) * 4U); CC_AP_STR(") + (acc ^ st0);\n");
        CC_AP_STR("        if ((mix & 3) == 0) {\n");
        CC_AP_STR("            st0 = (st0 << 3) ^ (mix + "); CC_AP_U32(seed + 11U); CC_AP_STR(");\n");
        CC_AP_STR("            st1 += (st0 >> 2) - i;\n");
        CC_AP_STR("        } else if ((mix & 1) != 0) {\n");
        CC_AP_STR("            st1 = (st1 * 5) ^ (st0 + i * 8);\n");
        CC_AP_STR("            st0 -= (st1 >> 4) + "); CC_AP_U32(seed & 63U); CC_AP_STR(";\n");
        CC_AP_STR("        } else {\n");
        CC_AP_STR("            st0 ^= (st1 << 1) + (mix * 2);\n");
        CC_AP_STR("        }\n");
        CC_AP_STR("        tab[i] = st0 ^ st1;\n");
        CC_AP_STR("        acc += tab[i] ^ (acc >> 5);\n");
        CC_AP_STR("    }\n");
        CC_AP_STR("    long lo = 0, hi = 31;\n");
        CC_AP_STR("    while (lo < hi) {\n");
        CC_AP_STR("        long lv = tab[lo], hv = tab[hi];\n");
        CC_AP_STR("        if (lv > hv) {\n");
        CC_AP_STR("            tab[lo] = hv + 0;\n");
        CC_AP_STR("            tab[hi] = lv * 1;\n");
        CC_AP_STR("            acc ^= (lv - hv) * 4;\n");
        CC_AP_STR("        } else {\n");
        CC_AP_STR("            acc += (hv & lv) + (lo << 2);\n");
        CC_AP_STR("        }\n");
        CC_AP_STR("        lo++;\n");
        CC_AP_STR("        hi--;\n");
        CC_AP_STR("    }\n");
        CC_AP_STR("    for (long k = 1; k < n && k < 31; k++) {\n");
        CC_AP_STR("        long u = tab[k - 1] + tab[k];\n");
        CC_AP_STR("        long v = tab[k] ^ tab[k + 1];\n");
        CC_AP_STR("        long cse1 = (u * 8) + (v ^ "); CC_AP_U32(seed * 7U); CC_AP_STR(");\n");
        CC_AP_STR("        long cse2 = (u * 8) + (v ^ "); CC_AP_U32(seed * 7U); CC_AP_STR(");\n");
        CC_AP_STR("        long dead = (u - v) * 17 + 99;\n");
        CC_AP_STR("        tab[k] = (cse1 >> 1) + (cse2 & 255);\n");
        CC_AP_STR("        if (tab[k] < 0) tab[k] = -tab[k];\n");
        CC_AP_STR("        acc = (acc * 3) ^ tab[k];\n");
        CC_AP_STR("    }\n");
        if (fn_i > 0) {
            CC_AP_STR("    acc ^= sdp_kern_"); CC_AP_U32(mod_id); CC_AP_STR("_"); CC_AP_U32(fn_i - 1);
            CC_AP_STR("(acc, st0, st1, 8);\n");
        }
        CC_AP_STR("    return acc ^ tab[n & 31];\n");
        CC_AP_STR("}\n");
    }
    if (p < cap) dst[p] = '\0';
    if (out_lines) *out_lines = lines;
    #undef CC_AP_STR
    #undef CC_AP_U32
    return p;
}

#endif /* SDP_CPUPROBE_CC_H */
