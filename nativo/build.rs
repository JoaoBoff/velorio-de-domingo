fn main() {
    // No Windows, junta na própria DLL o que o compilador usa, para não levar mais arquivos com o jogo.
    if std::env::var("TARGET").unwrap().contains("windows-gnu") {
        println!("cargo:rustc-link-arg=-static-libgcc");
    } else {
        // No Linux, procura a biblioteca da Steam na mesma pasta.
        println!("cargo:rustc-link-arg=-Wl,-rpath,$ORIGIN");
    }
}
