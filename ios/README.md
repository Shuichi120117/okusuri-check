# お薬チェック iOS 試作版

MacのXcodeでiOS App (SwiftUI, Swift, iOS 17以上) を新規作成し、生成されたAppとContentViewのSwiftファイルを削除して OkusuriApp.swift をターゲットに追加してください。Signing & Capabilitiesで自分のTeamを選択し、iPhoneを接続してRunします。薬は端末内で登録してください。通知許可を押してください。

通知は14日分を予約し、起動・記録時に更新します。全項目記録済みの時間帯は通知を予約しません。HealthKit連携は未実装です。Xcodeビルド・実機テスト未実施。服薬判断には使用せず、記録確認用です。
