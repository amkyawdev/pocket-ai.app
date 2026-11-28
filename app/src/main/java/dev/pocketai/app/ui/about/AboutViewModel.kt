package dev.pocketai.app.ui.about

import androidx.lifecycle.ViewModel
import dev.pocketai.app.domain.model.AppInfo
import dev.pocketai.app.domain.repository.AppInfoRepository

class AboutViewModel(
    appInfoRepository: AppInfoRepository,
) : ViewModel() {
    val appInfo: AppInfo = appInfoRepository.getAppInfo()
}