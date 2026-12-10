import Foundation

extension LanguageCatalog {
    /// Julia. Port of highlight.js `languages/julia.js`.
    public static let julia = LanguageDescriptor(name: "julia", aliases: []) {
        // ref: https://docs.julialang.org/en/v1/manual/variables/#Allowed-Variable-Names
        // JS (non-`u` regex) `\u00A1-\uFFFF` covers every UTF-16 code unit in
        // that range, including both halves of a surrogate pair. ICU matches by
        // code point, so the upper bound is widened to U+10FFFF to keep astral
        // characters inside identifiers as in highlight.js.
        let variableNameRe = #"[A-Za-z_\x{00A1}-\x{10FFFF}][A-Za-z_0-9\x{00A1}-\x{10FFFF}]*"#

        // Word lists generated from the pinned julia.js (KEYWORD_LIST,
        // LITERAL_LIST, BUILT_IN_LIST). `true`/`false` appear in both the
        // keyword and literal lists; highlight.js's later `literal` group wins,
        // so they are dropped from the keyword list here.
        let keywordList: [String] = [
            "baremodule", "begin", "break", "catch", "ccall", "const", "continue", "do", "else",
            "elseif", "end", "export", "finally", "for", "function", "global", "if", "import",
            "in", "isa", "let", "local", "macro", "module", "quote", "return", "try", "using",
            "where", "while",
        ]
        let literalList: [String] = [
            "ARGS", "C_NULL", "DEPOT_PATH", "ENDIAN_BOM", "ENV", "Inf", "Inf16", "Inf32",
            "Inf64", "InsertionSort", "LOAD_PATH", "MergeSort", "NaN", "NaN16", "NaN32",
            "NaN64", "PROGRAM_FILE", "QuickSort", "RoundDown", "RoundFromZero", "RoundNearest",
            "RoundNearestTiesAway", "RoundNearestTiesUp", "RoundToZero", "RoundUp", "VERSION|0",
            "devnull", "false", "im", "missing", "nothing", "pi", "stderr", "stdin", "stdout",
            "true", "undef", "π", "ℯ",
        ]
        let builtInList: [String] = [
            "AbstractArray", "AbstractChannel", "AbstractChar", "AbstractDict",
            "AbstractDisplay", "AbstractFloat", "AbstractIrrational", "AbstractMatrix",
            "AbstractRange", "AbstractSet", "AbstractString", "AbstractUnitRange",
            "AbstractVecOrMat", "AbstractVector", "Any", "ArgumentError", "Array",
            "AssertionError", "BigFloat", "BigInt", "BitArray", "BitMatrix", "BitSet",
            "BitVector", "Bool", "BoundsError", "CapturedException", "CartesianIndex",
            "CartesianIndices", "Cchar", "Cdouble", "Cfloat", "Channel", "Char", "Cint",
            "Cintmax_t", "Clong", "Clonglong", "Cmd", "Colon", "Complex", "ComplexF16",
            "ComplexF32", "ComplexF64", "CompositeException", "Condition", "Cptrdiff_t",
            "Cshort", "Csize_t", "Cssize_t", "Cstring", "Cuchar", "Cuint", "Cuintmax_t",
            "Culong", "Culonglong", "Cushort", "Cvoid", "Cwchar_t", "Cwstring", "DataType",
            "DenseArray", "DenseMatrix", "DenseVecOrMat", "DenseVector", "Dict",
            "DimensionMismatch", "Dims", "DivideError", "DomainError", "EOFError", "Enum",
            "ErrorException", "Exception", "ExponentialBackOff", "Expr", "Float16", "Float32",
            "Float64", "Function", "GlobalRef", "HTML", "IO", "IOBuffer", "IOContext",
            "IOStream", "IdDict", "IndexCartesian", "IndexLinear", "IndexStyle", "InexactError",
            "InitError", "Int", "Int128", "Int16", "Int32", "Int64", "Int8", "Integer",
            "InterruptException", "InvalidStateException", "Irrational", "KeyError", "LinRange",
            "LineNumberNode", "LinearIndices", "LoadError", "MIME", "Matrix", "Method",
            "MethodError", "Missing", "MissingException", "Module", "NTuple", "NamedTuple",
            "Nothing", "Number", "OrdinalRange", "OutOfMemoryError", "OverflowError", "Pair",
            "PartialQuickSort", "PermutedDimsArray", "Pipe", "ProcessFailedException", "Ptr",
            "QuoteNode", "Rational", "RawFD", "ReadOnlyMemoryError", "Real", "ReentrantLock",
            "Ref", "Regex", "RegexMatch", "RoundingMode", "SegmentationFault", "Set", "Signed",
            "Some", "StackOverflowError", "StepRange", "StepRangeLen", "StridedArray",
            "StridedMatrix", "StridedVecOrMat", "StridedVector", "String", "StringIndexError",
            "SubArray", "SubString", "SubstitutionString", "Symbol", "SystemError", "Task",
            "TaskFailedException", "Text", "TextDisplay", "Timer", "Tuple", "Type", "TypeError",
            "TypeVar", "UInt", "UInt128", "UInt16", "UInt32", "UInt64", "UInt8",
            "UndefInitializer", "UndefKeywordError", "UndefRefError", "UndefVarError", "Union",
            "UnionAll", "UnitRange", "Unsigned", "Val", "Vararg", "VecElement", "VecOrMat",
            "Vector", "VersionNumber", "WeakKeyDict", "WeakRef",
        ]

        func keywords() -> Keywords {
            Keywords(
                pattern: variableNameRe,
                [
                    "keyword": Keywords.Group(words: keywordList),
                    "literal": Keywords.Group(words: literalList),
                    "built_in": Keywords.Group(words: builtInList),
                ]
            )
        }

        // ref: https://docs.julialang.org/en/v1/manual/integers-and-floating-point-numbers/
        let number = Mode(
            scope: "number",
            begin: .re(#"(\b0x[\d_]*(\.[\d_]*)?|0x\.\d[\d_]*)p[-+]?\d+|\b0[box][a-fA-F0-9][a-fA-F0-9_]*|(\b\d[\d_]*(\.[\d_]*)?|\.\d[\d_]*)([eEfF][-+]?\d+)?"#),
            relevance: 0
        )

        let char = Mode(
            scope: "string",
            begin: .re(#"'(.|\\[xXuU][a-zA-Z0-9]+)'"#)
        )

        let interpolation = Mode(
            scope: "subst",
            begin: .re(#"\$\("#),
            end: .re(#"\)"#),
            keywords: keywords()
        )

        let interpolatedVariable = Mode(
            scope: "variable",
            begin: .re(#"\$"# + variableNameRe)
        )

        // TODO (upstream): neatly escape normal code in string literal
        let string = Mode(
            scope: "string",
            contains: [
                CommonModes.backslashEscape,
                interpolation,
                interpolatedVariable,
            ],
            variants: [
                Mode(begin: .re(#"\w*\"\"\""#), end: .re(#"\"\"\"\w*"#), relevance: 10),
                Mode(begin: .re(#"\w*""#), end: .re(#""\w*"#)),
            ]
        )

        let command = Mode(
            scope: "string",
            begin: "`",
            end: "`",
            contains: [
                CommonModes.backslashEscape,
                interpolation,
                interpolatedVariable,
            ]
        )

        let macroCall = Mode(
            scope: "meta",
            begin: .re("@" + variableNameRe)
        )

        let comment = Mode(
            scope: "comment",
            variants: [
                Mode(begin: "#=", end: "=#", relevance: 10),
                Mode(begin: "#", end: "$"),
            ]
        )

        let contains: [Mode] = [
            number,
            char,
            string,
            command,
            macroCall,
            comment,
            CommonModes.hashCommentMode,
            Mode(
                scope: "keyword",
                begin: .re(#"\b(((abstract|primitive)\s+)type|(mutable\s+)?struct)\b"#)
            ),
            Mode(begin: .re("<:")), // relevance booster
        ]
        interpolation.contains = contains

        return LanguageDefinition(
            name: "julia",
            aliases: [],
            root: Mode(
                keywords: keywords(),
                illegal: ["</"],
                contains: contains
            )
        )
    }
}
