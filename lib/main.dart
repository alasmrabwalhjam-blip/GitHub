workflows:
  android-workflow:
    name: أغاني عبد الخالق الحويدري
    max_build_duration: 60

    environment:
      flutter: stable

    scripts:
      - name: Generate Flutter Android project
        script: flutter create --platforms=android --project-name abdulkhaliq_music .

      - name: Add Android internet permission
        script: |
          python3 - <<'PY'
          import re
          from pathlib import Path

          p = Path("android/app/src/main/AndroidManifest.xml")
          s = p.read_text(encoding="utf-8")

          permission = 'android.permission.INTERNET'

          if permission not in s:
              s = re.sub(
                  r'(<manifest\b[^>]*>)',
                  r'\1\n    <uses-permission android:name="android.permission.INTERNET"/>',
                  s,
                  count=1
              )

          p.write_text(s, encoding="utf-8")
          print("Internet permission added successfully")
          PY

      - name: Set Arabic app name
        script: |
          python3 -c 'import re; p="android/app/src/main/AndroidManifest.xml"; s=open(p).read(); s=re.sub(r"android:label=\"[^\"]*\"", "android:label=\"أغاني عبد الخالق الحويدري\"", s, count=1); open(p,"w").write(s)'

      - name: Set Android compile SDK to 36
        script: |
          if [ -f android/app/build.gradle.kts ]; then
            sed -i.bak 's/compileSdk = flutter.compileSdkVersion/compileSdk = 36/' android/app/build.gradle.kts
          elif [ -f android/app/build.gradle ]; then
            sed -i.bak 's/compileSdkVersion flutter.compileSdkVersion/compileSdkVersion 36/' android/app/build.gradle
          else
            echo "Android app Gradle file not found"
            exit 1
          fi

      - name: Get Flutter packages
        script: flutter pub get

      - name: Build Android APK
        script: flutter build apk --release

    artifacts:
      - build/app/outputs/flutter-apk/*.apk
      
