module Adebeo
  module Webglbimporter

    # Variable de classe pour garder la référence au dialog
    @browser_dialog = nil

    # ============================================
    # DISCLAIMERS - VERSION FRANÇAISE
    # ============================================

    # Texte court pour affichage dans l'extension (dialog ou premier lancement)
    DISCLAIMER_FR = <<~TEXT
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      GLB Web Importer - Extension SketchUp
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

      ⚠️  AVERTISSEMENT IMPORTANT

      Cette extension est destinée à un USAGE PERSONNEL
      et NON-COMMERCIAL uniquement.

      Les modèles 3D téléchargés restent la propriété
      de leurs créateurs respectifs.

      Il appartient à l'utilisateur de vérifier les droits
      d'utilisation applicables à chaque modèle téléchargé.

      Adebeo décline toute responsabilité quant à l'usage
      des modèles 3D téléchargés via cette extension.

      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      Extension libre de droits (Licence MIT)
      © 2026 Adebeo - https://adebeo.com
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    TEXT

    # Version très courte pour la console Ruby
    DISCLAIMER_SHORT_FR = "GLB Web Importer © Adebeo - Usage personnel uniquement. Vérifiez les droits des modèles téléchargés."

    # ============================================
    # DISCLAIMERS - ENGLISH VERSION
    # ============================================

    DISCLAIMER_EN = <<~TEXT
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      GLB Web Importer - SketchUp Extension
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

      ⚠️  IMPORTANT WARNING

      This extension is intended for PERSONAL
      and NON-COMMERCIAL use only.

      Downloaded 3D models remain the property
      of their respective creators.

      It is the user's responsibility to verify
      the usage rights applicable to each downloaded model.

      Adebeo disclaims all responsibility regarding
      the use of 3D models downloaded via this extension.

      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      Open-source extension (MIT License)
      © 2026 Adebeo - https://adebeo.com
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    TEXT

    DISCLAIMER_SHORT_EN = "GLB Web Importer © Adebeo - Personal use only. Verify downloaded models' rights."

    def self.show_browser
      self.show_legal_notification
      # Si le dialog existe déjà, le ramener au premier plan
      if @browser_dialog && @browser_dialog.visible?
        @browser_dialog.bring_to_front
        return
      end

      @browser_dialog = ::UI::HtmlDialog.new(
        {
          :dialog_title => "GLB Browser",
          :preferences_key => "com.adebeo.glbimporter",
          :scrollable => true,
          :resizable => true,
          :width => 1200,
          :height => 800,
          :left => 100,
          :top => 100
        }
      )

      # Callback quand la fenêtre se ferme
      @browser_dialog.set_on_closed {
        @browser_dialog = nil
      }

      @browser_dialog.set_url("https://www.google.com")
      @browser_dialog.add_action_callback('download_and_import') {|action_context, result|
        if result && !result.empty?
          download_and_import(result)
        else
          ::UI.messagebox("Aucun fichier GLB trouvé sur cette page")
        end
      }

      @browser_dialog.show
    end

    def self.import_glb
      # Vérifier si le navigateur est ouvert
      unless @browser_dialog && @browser_dialog.visible?
        self.show_browser
      end

      # Exécuter le script de détection sur la page courante
      # Le script JavaScript appellera directement le callback download_and_import
      @browser_dialog.execute_script(find_glb_script)
    end

    def self.find_glb_script
      <<~'JS'
        (function() {
          let glbUrl = null;

          // 1. Chercher dans les liens directs <a href="*.glb">
          const directLinks = document.querySelectorAll('a[href*=".glb"]');
          if (directLinks.length > 0) {
            glbUrl = directLinks[0].href;
            console.log('GLB trouvé dans lien direct:', glbUrl);
            window.sketchup.download_and_import(glbUrl);
            return;
          }

          // 2. Chercher dans tous les attributs possibles
          const attributes = ['href', 'src', 'data-src', 'data-url', 'data-model-url', 'data-model', 'data-3d-model'];
          const allElements = document.querySelectorAll('*');

          for (let el of allElements) {
            for (let attr of attributes) {
              const value = el.getAttribute(attr);
              if (value && value.toLowerCase().includes('.glb')) {
                glbUrl = value;
                console.log('GLB trouvé dans attribut', attr + ':', glbUrl);
                window.sketchup.download_and_import(glbUrl);
                return;
              }
            }
          }

          // 3. Chercher dans le contenu texte de scripts JSON
          const scripts = document.querySelectorAll('script[type="application/json"], script[type="application/ld+json"]');
          for (let script of scripts) {
            if (script.textContent.includes('.glb')) {
              const match = script.textContent.match(/(https?:\/\/[^\s"']+\.glb[^\s"']*)/i);
              if (match) {
                glbUrl = match[1];
                console.log('GLB trouvé dans script JSON', glbUrl);
                window.sketchup.download_and_import(glbUrl);
                return;
              }
            }
          }

          // 4. Chercher dans le contenu de la page avec regex
          const pageContent = document.documentElement.innerHTML;
          const match = pageContent.match(/(https?:\/\/[^\s"'<>]+\.glb[^\s"'<>]*)/i);
          if (match) {
            glbUrl = match[1];
            console.log('GLB trouvé dans le contenu de la page:', glbUrl);
            window.sketchup.download_and_import(glbUrl);
            return;
          }

          // Aucun GLB trouvé
          window.sketchup.download_and_import(null);
        })();
      JS
    end


    def self.download_and_import(url)
      return if url.nil? || url.empty?

      begin
        require 'uri'

        # Créer un dossier temporaire
        temp_dir = File.join(Sketchup.temp_dir, "glb_import")
        Dir.mkdir(temp_dir) unless Dir.exist?(temp_dir)

        filename = File.basename(URI.parse(url).path)
        filename = "#{Time.now.strftime('%Y%m%d_%H%M%S')}_model.glb" if filename.empty? || !filename.include?('.glb')
        filepath = File.join(temp_dir, filename)
        puts filepath

        # Message de progression
        Sketchup.status_text = "Téléchargement du modèle GLB..."

        # Télécharger le fichier de manière asynchrone
        download_file(url, filepath) do |success, error_message|
          if success
            Sketchup.status_text = "Import du modèle dans SketchUp..."

            # Importer dans SketchUp
            import_glb_file(filepath)

            Sketchup.status_text = ""
          else
            UI.messagebox("Erreur lors du téléchargement : #{error_message}")
            puts "Erreur GLBImporter: #{error_message}"
            Sketchup.status_text = ""
          end
        end

      rescue => e
        UI.messagebox("Erreur lors de l'import : #{e.message}")
        puts "Erreur GLBImporter: #{e.message}"
        puts e.backtrace
        Sketchup.status_text = ""
      end
    end

    def self.download_file(url, filepath, max_redirects = 5, &callback)
      if max_redirects <= 0
        callback.call(false, "Trop de redirections") if callback
        return
      end

      # Utiliser l'API HTTP de SketchUp (compatible avec l'environnement SketchUp)
      headers = {
        'User-Agent' => 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
      }
      request = Sketchup::Http::Request.new(url, Sketchup::Http::GET)
      request.headers = headers

      # Démarrer la requête de manière asynchrone
      request.start do |_req, response|
        begin
          case response.status_code
          when 300..399
            # Gérer les redirections HTTP
            redirect_url = response.headers['Location'] || response.headers['location']
            if redirect_url
              # Redirection récursive
              download_file(redirect_url, filepath, max_redirects - 1, &callback)
            else
              callback.call(false, "Redirection sans URL de destination") if callback
            end
          when 200..299
            # Succès - écrire le contenu dans le fichier
            File.open(filepath, 'wb') do |file|
              file.write(response.body)
            end
            callback.call(true, nil) if callback
          else
            callback.call(false, "Erreur HTTP #{response.status_code}") if callback
          end
        rescue => e
          callback.call(false, e.message) if callback
        end
      end
    end

    def self.import_glb_file(filepath)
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
      model.start_operation('Import GLB Model', true)
      begin
        status = model.import(filepath, false) # false = pas de summary dialog
        # definition = model.definitions.load(filepath)
        # model.place_component(definition)
        model.commit_operation

        if status
          ::UI.messagebox("Modèle GLB importé avec succès !")
        else
          model.abort_operation
          ::UI.messagebox("Échec de l'import du modèle. Le format n'est peut-être pas supporté.")
        end
      rescue => e
        model.abort_operation
        ::UI.messagebox("Erreur lors de l'import : #{e.message}")
      end
    end

    def self.show_legal_notification
      # Récupérer le compteur d'utilisation depuis les préférences
      usage_count = Sketchup.read_default("Adebeo_GLBImporter", "usage_count", 0).to_i

      # Incrémenter le compteur
      usage_count += 1

      # Sauvegarder le nouveau compteur
      Sketchup.write_default("Adebeo_GLBImporter", "usage_count", usage_count)

      # Afficher le disclaimer si c'est le premier lancement ou tous les 10 lancements
      if usage_count == 1 || usage_count % 10 == 0
        # Détecter la langue de SketchUp
        locale = Sketchup.get_locale.to_s.downcase
        is_french = locale.start_with?('fr')

        # Choisir les textes en fonction de la langue
        if is_french
          dialog_title = "GLB Web Importer - Avertissement"
          warning_title = "⚠️ Avertissement Important"
          personal_use = "Usage personnel et non-commercial uniquement."
          bullet_1 = "Les modèles 3D téléchargés restent la <strong>propriété de leurs créateurs</strong>."
          bullet_2 = "Il appartient à l'utilisateur de <strong>vérifier les droits d'utilisation</strong> de chaque modèle."
          bullet_3 = "Adebeo <strong>décline toute responsabilité</strong> quant à l'usage des modèles téléchargés."
          license_text = "Extension libre de droits (Licence MIT)"
          button_text = "J'ai compris"
          usage_label = "Utilisation n°"
          disclaimer_short = DISCLAIMER_SHORT_FR
        else
          dialog_title = "GLB Web Importer - Warning"
          warning_title = "⚠️ Important Warning"
          personal_use = "Personal and non-commercial use only."
          bullet_1 = "Downloaded 3D models remain the <strong>property of their respective creators</strong>."
          bullet_2 = "It is the user's responsibility to <strong>verify the usage rights</strong> for each model."
          bullet_3 = "Adebeo <strong>disclaims all responsibility</strong> regarding the use of downloaded models."
          license_text = "Open-source extension (MIT License)"
          button_text = "I understand"
          usage_label = "Usage #"
          disclaimer_short = DISCLAIMER_SHORT_EN
        end

        # Afficher le disclaimer dans une boîte de dialogue HTML
        dialog = ::UI::HtmlDialog.new(
          {
            :dialog_title => dialog_title,
            :preferences_key => "com.adebeo.glbimporter.disclaimer",
            :scrollable => false,
            :resizable => false,
            :width => 550,
            :height => 400,
            :left => 200,
            :top => 200,
            :style => ::UI::HtmlDialog::STYLE_DIALOG
          }
        )

        # Construire le HTML complet
        html_content = <<~HTML
          <!DOCTYPE html>
          <html>
          <head>
            <meta charset="UTF-8">
            <style>
              body {
                font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Arial, sans-serif;
                margin: 0;
                padding: 20px;
                background: #f5f5f5;
              }
              .container {
                background: white;
                padding: 30px;
                border-radius: 8px;
                box-shadow: 0 2px 10px rgba(0,0,0,0.1);
              }
              h2 {
                color: #d35400;
                margin-top: 0;
                margin-bottom: 20px;
                font-size: 20px;
              }
              p, li {
                line-height: 1.8;
                color: #333;
                font-size: 14px;
              }
              ul {
                padding-left: 20px;
              }
              strong {
                color: #000;
              }
              hr {
                margin: 25px 0;
                border: none;
                border-top: 1px solid #ddd;
              }
              .footer {
                font-size: 12px;
                color: #666;
                margin-top: 20px;
              }
              .footer a {
                color: #3498db;
                text-decoration: none;
              }
              .footer a:hover {
                text-decoration: underline;
              }
              .button-container {
                text-align: center;
                margin-top: 25px;
              }
              button {
                background: #3498db;
                color: white;
                border: none;
                padding: 12px 30px;
                border-radius: 5px;
                font-size: 14px;
                cursor: pointer;
                font-weight: bold;
              }
              button:hover {
                background: #2980b9;
              }
              .usage-info {
                text-align: center;
                color: #7f8c8d;
                font-size: 12px;
                margin-top: 15px;
                font-style: italic;
              }
            </style>
          </head>
          <body>
            <div class="container">
              <h2>#{warning_title}</h2>

              <p><strong>#{personal_use}</strong></p>

              <ul>
                <li>#{bullet_1}</li>
                <li>#{bullet_2}</li>
                <li>#{bullet_3}</li>
              </ul>

              <hr>

              <div class="footer">
                #{license_text}<br>
                © 2026 Adebeo - <a href="https://adebeo.com" target="_blank">adebeo.com</a>
              </div>

              <div class="button-container">
                <button onclick="window.location='sketchup:close'">#{button_text}</button>
              </div>

              <div class="usage-info">
                #{usage_label}#{usage_count}
              </div>
            </div>
          </body>
          </html>
        HTML

        dialog.set_html(html_content)
        dialog.show

        # Afficher aussi dans la console Ruby pour référence
        puts "\n" + disclaimer_short + "\n"
      end

      usage_count
    end

  end
end
