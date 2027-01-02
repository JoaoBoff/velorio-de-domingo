//! A Steam, só com o que o jogo usa: o nome de quem joga e a oficina.
//! O resto do jogo fala com isto só por `jogo/oficina.gd`.
use godot::prelude::*;
use std::path::PathBuf;
use std::sync::mpsc::{channel, Receiver, Sender};
use steamworks::{AppId, Client, FileType, ItemState, PublishedFileId, PublishedFileVisibility, SteamError, UpdateWatchHandle, UpdateStatus};

enum Aviso {
    Criado(u64),
    Publicado(u64, bool),
    Falhou(String),
}

struct Pedido {
    pasta: PathBuf,
    capa: PathBuf,
    titulo: String,
    texto: String,
    marcas: Vec<String>,
    visivel: i32,
    nota: String,
}

#[derive(GodotClass)]
#[class(base=RefCounted)]
struct PonteSteam {
    base: Base<RefCounted>,
    steam: Option<Client>,
    app: u32,
    manda: Sender<Aviso>,
    recebe: Receiver<Aviso>,
    pedido: Option<Pedido>,
    subindo: Option<UpdateWatchHandle>,
}

#[godot_api]
impl IRefCounted for PonteSteam {
    fn init(base: Base<RefCounted>) -> Self {
        let (manda, recebe) = channel();
        Self { base, steam: None, app: 0, manda, recebe, pedido: None, subindo: None }
    }
}

fn explicar(e: SteamError) -> String {
    match e {
        SteamError::InsufficientPrivilege => "Tua conta da Steam está impedida de publicar.".into(),
        SteamError::Banned => "Tua conta não pode publicar na oficina deste jogo.".into(),
        SteamError::Timeout => "A Steam demorou demais para responder. Tenta de novo.".into(),
        SteamError::NotLoggedOn => "Entra na tua conta da Steam primeiro.".into(),
        SteamError::ServiceUnavailable => "A oficina da Steam está fora do ar. Tenta mais tarde.".into(),
        SteamError::LimitExceeded => "A Steam recusou: a capa passa de 1 MB ou acabou o espaço da tua conta.".into(),
        SteamError::FileNotFound => "Esse baralho não existe mais na oficina.".into(),
        SteamError::AccessDenied => "Esse baralho da oficina é de outra conta.".into(),
        outro => format!("A Steam recusou: {outro}."),
    }
}

#[godot_api]
impl PonteSteam {
    /// `id` é o número do item na oficina. `aceitar`: a pessoa ainda precisa aceitar o acordo da oficina.
    #[signal]
    fn publicado(id: i64, aceitar: bool);
    /// O item já existe, mas o conteúdo ainda vai subir. É a hora de guardar o número.
    #[signal]
    fn criado(id: i64);
    #[signal]
    fn falhou(motivo: GString);

    /// Falso quando a Steam não está aberta ou a conta não tem o jogo.
    #[func]
    fn ligar(&mut self, app: u32) -> bool {
        self.app = app;
        match Client::init_app(app) {
            Ok(c) => {
                self.steam = Some(c);
                true
            }
            Err(e) => {
                godot_print!("Steam: {e}");
                false
            }
        }
    }

    #[func]
    fn nome(&self) -> GString {
        self.steam.as_ref().map(|s| GString::from(&s.friends().name())).unwrap_or_default()
    }

    /// Para chamar a cada quadro: é aqui que chegam as respostas da Steam.
    #[func]
    fn rodar(&mut self) {
        let Some(steam) = self.steam.clone() else { return };
        steam.run_callbacks();
        while let Ok(a) = self.recebe.try_recv() {
            match a {
                Aviso::Criado(id) => {
                    self.base_mut().emit_signal("criado", &[(id as i64).to_variant()]);
                    if let Some(p) = self.pedido.take() {
                        self.subir(id, p);
                    }
                }
                Aviso::Publicado(id, aceitar) => {
                    self.subindo = None;
                    self.base_mut().emit_signal("publicado", &[(id as i64).to_variant(), aceitar.to_variant()]);
                }
                Aviso::Falhou(m) => {
                    self.subindo = None;
                    self.pedido = None;
                    self.base_mut().emit_signal("falhou", &[GString::from(&m).to_variant()]);
                }
            }
        }
    }

    /// Com `id` 0 cria um item novo; senão, atualiza aquele. `visivel`: 0 todos, 1 amigos, 2 só eu.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn publicar(&mut self, id: i64, pasta: GString, capa: GString, titulo: GString, texto: GString, marcas: PackedStringArray, visivel: i32, nota: GString) {
        let Some(steam) = self.steam.clone() else { return };
        let pedido = Pedido {
            pasta: PathBuf::from(pasta.to_string()),
            capa: PathBuf::from(capa.to_string()),
            titulo: titulo.to_string(),
            texto: texto.to_string(),
            marcas: marcas.as_slice().iter().map(|m| m.to_string()).collect(),
            visivel,
            nota: nota.to_string(),
        };
        if id != 0 {
            return self.subir(id as u64, pedido);
        }
        self.pedido = Some(pedido);
        let manda = self.manda.clone();
        steam.ugc().create_item(AppId(self.app), FileType::Community, move |r| {
            let _ = manda.send(match r {
                Ok((id, _)) => Aviso::Criado(id.0),
                Err(e) => Aviso::Falhou(explicar(e)),
            });
        });
    }

    fn subir(&mut self, id: u64, p: Pedido) {
        let Some(steam) = self.steam.clone() else { return };
        let manda = self.manda.clone();
        let visivel = match p.visivel {
            1 => PublishedFileVisibility::FriendsOnly,
            2 => PublishedFileVisibility::Private,
            _ => PublishedFileVisibility::Public,
        };
        let pedido = steam
            .ugc()
            .start_item_update(AppId(self.app), PublishedFileId(id))
            .title(&p.titulo)
            .description(&p.texto)
            .tags(p.marcas, false)
            .visibility(visivel)
            .content_path(&p.pasta)
            .preview_path(&p.capa);
        self.subindo = Some(pedido.submit(Some(&p.nota), move |r| {
            let _ = manda.send(match r {
                Ok((id, aceitar)) => Aviso::Publicado(id.0, aceitar),
                Err(e) => Aviso::Falhou(explicar(e)),
            });
        }));
    }

    /// De 0 a 1, enquanto sobe.
    #[func]
    fn progresso(&self) -> f32 {
        let Some(s) = self.subindo.as_ref() else { return 0.0 };
        let (fase, feito, total) = s.progress();
        let parte = if total > 0 { feito as f32 / total as f32 } else { 0.0 };
        match fase {
            UpdateStatus::UploadingContent => 0.2 + 0.6 * parte,
            UpdateStatus::UploadingPreviewFile => 0.85,
            UpdateStatus::CommittingChanges => 0.95,
            _ => 0.1,
        }
    }

    /// Os baralhos que a pessoa assinou: [{id, pasta}]. A pasta vem vazia enquanto a Steam ainda baixa.
    #[func]
    fn assinados(&self) -> Array<Dictionary<Variant, Variant>> {
        let mut lista = Array::new();
        let Some(steam) = self.steam.as_ref() else { return lista };
        let ugc = steam.ugc();
        for id in ugc.subscribed_items(false) {
            let estado = ugc.item_state(id);
            if estado.contains(ItemState::NEEDS_UPDATE) && !estado.intersects(ItemState::DOWNLOADING | ItemState::DOWNLOAD_PENDING) {
                ugc.download_item(id, true);
            }
            let pasta = if estado.contains(ItemState::INSTALLED) { ugc.item_install_info(id).map(|i| i.folder).unwrap_or_default() } else { String::new() };
            let mut d: Dictionary<Variant, Variant> = Dictionary::new();
            d.set("id", id.0 as i64);
            d.set("pasta", &GString::from(&pasta));
            lista.push(&d);
        }
        lista
    }
}
