package com.runbeat.runbeat

import android.service.notification.NotificationListenerService

/**
 * Dịch vụ rỗng — Android yêu cầu app phải có một NotificationListenerService
 * (và được người dùng bật "Quyền truy cập thông báo") thì mới đọc được
 * tên bài hát từ các app nhạc. RunBeat không đọc nội dung thông báo nào.
 */
class MusicListenerService : NotificationListenerService()
