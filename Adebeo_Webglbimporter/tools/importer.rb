module Adebeo
  module Webglbimporter

    def self.show_browser
      dialog = ::UI::HtmlDialog.new(
        {
          :dialog_title => "IKEA Browser",
          :preferences_key => "com.adebeo.ikeaimporter",
          :scrollable => true,
          :resizable => true,
          :width => 1200,
          :height => 800,
          :left => 100,
          :top => 100
        }
      )

      # Callback quand on clique sur le bouton de téléchargement
      dialog.add_action_callback("download_glb") { |action_context, glb_url|
        download_and_import(glb_url)
        dialog.close
      }

      # Callback quand la fenêtre se ferme
      dialog.set_on_closed {
        # Optionnel : on peut aussi importer automatiquement à la fermeture
      }

      dialog.set_url("https://www.ikea.com")

      # Attendre que la page soit chargée avant d'injecter le script
      dialog.add_action_callback("page_loaded") { |action_context|
        dialog.execute_script(inject_glb_detector)
      }

      dialog.show
    end

    def self.inject_glb_detector
      <<-JS
        (function() {
          // Créer l'overlay en haut à droite
          const overlay = document.createElement('div');
          overlay.id = 'sketchup-glb-overlay';
          overlay.style.cssText = `
            position: fixed;
            top: 20px;
            right: 20px;
            background: white;
            border: 2px solid #0058a3;
            border-radius: 8px;
            padding: 12px 16px;
            box-shadow: 0 4px 12px rgba(0,0,0,0.15);
            z-index: 999999;
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif;
            font-size: 14px;
            display: none;
            min-width: 200px;
          `;

          overlay.innerHTML = `
            <div style="display: flex; align-items: center; gap: 12px;">
              <div style="display: flex; align-items: center; gap: 8px; flex: 1;">
                <div id="glb-indicator" style="
                  width: 12px;
                  height: 12px;
                  border-radius: 50%;
                  background: #4caf50;
                "></div>
                <span id="glb-status" style="color: #333; font-weight: 500;">
                  Fichier GLB détecté
                </span>
              </div>
              <button id="download-btn" style="
                background: #0058a3;
                color: white;
                border: none;
                border-radius: 4px;
                padding: 6px 12px;
                cursor: pointer;
                font-size: 13px;
                font-weight: 500;
                transition: background 0.2s;
              ">
                Importer
              </button>
            </div>
          `;

          document.body.appendChild(overlay);

          // Styles hover pour le bouton
          const downloadBtn = document.getElementById('download-btn');
          downloadBtn.addEventListener('mouseenter', () => {
            downloadBtn.style.background = '#004080';
          });
          downloadBtn.addEventListener('mouseleave', () => {
            downloadBtn.style.background = '#0058a3';
          });

          let currentGlbUrl = null;

          // Fonction pour trouver les liens GLB
          function findGlbLinks() {
            // Chercher dans les liens directs
            let links = Array.from(document.querySelectorAll('a[href$=".glb"], a[href*=".glb"]'));

            // Chercher aussi dans les attributs data-* et autres
            const allElements = document.querySelectorAll('[href], [src], [data-src], [data-url]');
            allElements.forEach(el => {
              ['href', 'src', 'data-src', 'data-url'].forEach(attr => {
                const value = el.getAttribute(attr);
                if (value && value.includes('.glb')) {
                  links.push({ href: value });
                }
              });
            });

            return links.length > 0 ? links[0].href : null;
          }

          // Fonction pour mettre à jour l'affichage
          function updateOverlay() {
            const glbUrl = findGlbLinks();

            if (glbUrl && glbUrl !== currentGlbUrl) {
              currentGlbUrl = glbUrl;
              overlay.style.display = 'block';

              // Animation d'apparition
              overlay.style.opacity = '0';
              overlay.style.transform = 'translateY(-10px)';
              setTimeout(() => {
                overlay.style.transition = 'opacity 0.3s, transform 0.3s';
                overlay.style.opacity = '1';
                overlay.style.transform = 'translateY(0)';
              }, 10);
            } else if (!glbUrl && currentGlbUrl) {
              currentGlbUrl = null;
              overlay.style.display = 'none';
            }
          }

          // Surveiller périodiquement
          setInterval(updateOverlay, 1000);

          // Vérifier immédiatement
          updateOverlay();

          // Observer les changements DOM pour les sites dynamiques
          const observer = new MutationObserver(updateOverlay);
          observer.observe(document.body, {
            childList: true,
            subtree: true,
            attributes: true,
            attributeFilter: ['href', 'src', 'data-src', 'data-url']
          });

          // Gérer le clic sur le bouton de téléchargement
          downloadBtn.addEventListener('click', () => {
            if (currentGlbUrl) {
              // Envoyer l'URL à SketchUp
              if (window.sketchup) {
                window.sketchup.download_glb(currentGlbUrl);
              }

              // Feedback visuel
              downloadBtn.textContent = 'Importation...';
              downloadBtn.disabled = true;
              downloadBtn.style.background = '#999';
            }
          });

        })();
      JS
    end

    def self.download_and_import(url)
      return if url.nil? || url.empty?

      begin
        # Créer un dossier temporaire
        temp_dir = File.join(Sketchup.temp_dir, "ikea_import")
        Dir.mkdir(temp_dir) unless Dir.exist?(temp_dir)

        filename = File.basename(URI.parse(url).path)
        filename = "ikea_model.glb" if filename.empty? || !filename.include?('.glb')
        filepath = File.join(temp_dir, filename)

        # Message de progression
        Sketchup.status_text = "Téléchargement du modèle IKEA..."

        # Télécharger le fichier
        download_file(url, filepath)

        Sketchup.status_text = "Import du modèle dans SketchUp..."

        # Importer dans SketchUp
        import_glb(filepath)

        Sketchup.status_text = ""

      rescue => e
        ::UI.messagebox("Erreur lors de l'import : #{e.message}")
        puts "Erreur IkeaImporter: #{e.message}"
        puts e.backtrace
        Sketchup.status_text = ""
      end
    end

    def self.download_file(url, filepath)
      require 'net/http'
      require 'uri'
      require 'openssl'

      uri = URI.parse(url)

      Net::HTTP.start(uri.host, uri.port,
                      use_ssl: uri.scheme == 'https',
                      verify_mode: OpenSSL::SSL::VERIFY_NONE) do |http|
        request = Net::HTTP::Get.new(uri.request_uri)
        request['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'

        http.request(request) do |response|
          # Gérer les redirections
          case response
          when Net::HTTPRedirection
            download_file(response['location'], filepath)
            return
          end

          File.open(filepath, 'wb') do |file|
            response.read_body do |chunk|
              file.write(chunk)
            end
          end
        end
      end
    end

    def self.import_glb(filepath)
      model = Sketchup.active_model

      unless File.exist?(filepath)
        ::UI.messagebox("Fichier GLB introuvable")
        return
      end

      # Vérifier la taille du fichier
      file_size = File.size(filepath)
      if file_size == 0
        ::UI.messagebox("Le fichier téléchargé est vide")
        return
      end

      # Importer le GLB
      model.start_operation('Import IKEA Model', true)
      begin
        status = model.import(filepath, false) # false = pas de summary dialog
        model.commit_operation

        if status
          ::UI.messagebox("Modèle IKEA importé avec succès !")
        else
          model.abort_operation
          ::UI.messagebox("Échec de l'import du modèle. Le format n'est peut-être pas supporté.")
        end
      rescue => e
        model.abort_operation
        ::UI.messagebox("Erreur lors de l'import : #{e.message}")
      end
    end

  end
end
