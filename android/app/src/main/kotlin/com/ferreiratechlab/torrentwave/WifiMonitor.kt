package com.ferreiratechlab.torrentwave

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper

/**
 * Avisa quando a rede em uso passa a ser, ou deixa de ser, Wi-Fi ou cabo.
 *
 * Com VPN, o Android inclui nas capacidades dela o transporte real por baixo.
 */
class WifiMonitor(context: Context, private val onChange: (Boolean) -> Unit) :
    ConnectivityManager.NetworkCallback() {
    private val manager = context.getSystemService(ConnectivityManager::class.java)
    private var started = false
    private val main = Handler(Looper.getMainLooper())

    fun start(): Boolean {
        if (!started) manager.registerDefaultNetworkCallback(this)
        started = true
        return isWifi(manager.getNetworkCapabilities(manager.activeNetwork))
    }

    override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) =
        report(isWifi(capabilities))

    override fun onLost(network: Network) = report(false)

    private fun report(wifi: Boolean) {
        main.post { onChange(wifi) }
    }

    private fun isWifi(capabilities: NetworkCapabilities?) = capabilities != null &&
        (capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET))
}
