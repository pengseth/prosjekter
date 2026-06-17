Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$lat = "59.7817"; $lon = "10.6514"; $LocationId = "1-72837"
$stationId = "INESODDE13"
$apiKey = "e1f10a1e78da46f5b10a1e78da96f525"
$stationUrl = "https://api.weather.com/v2/pws/observations/current?stationId=$stationId&format=json&units=m&apiKey=$apiKey"

# Hent lokasjon fra public IP (prøve, men overskriver til Spro)
try {
    $geo = Invoke-RestMethod -Uri "http://ip-api.com/json" -UseBasicParsing -TimeoutSec 5
    $lat = ($geo.lat -replace ',', '.')
    $lon = ($geo.lon -replace ',', '.')
    $geoNavn = "$($geo.city), $($geo.regionName)"
} catch {
    $geoNavn = "Spro, Nesodden"
}

# Tving lokasjon til Spro, Nesodden uansett (override IP-lookup)
$lat = "59.7817"; $lon = "10.6514"; $geoNavn = "Spro, Nesodden"

function Get-VaerOgPollen {
    $result = @{ vaer = $null; pollen = $null }
    try {
        $r = Invoke-RestMethod -Uri "https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=$lat&lon=$lon" `
            -Headers @{"User-Agent"="VaerScript/1.0"} -TimeoutSec 10
        $d = $r.properties.timeseries[0].data.instant.details
        $sym = $r.properties.timeseries[0].data.next_1_hours.summary.symbol_code
        $tekst = switch -Wildcard ($sym) {
            "clearsky*" { "Klarvær" } "fair*" { "Pent vær" } "partlycloudy*" { "Delvis skyet" }
            "cloudy*" { "Overskyet" } "rain*" { "Regn" } "snow*" { "Snø" } "fog*" { "Tåke" }
            "thunder*" { "Torden" } default { $sym }
        }
        $ret = @("N","NO","O","SO","S","SV","V","NV")[[math]::Round($d.wind_from_direction/45)%8]
        $result.vaer = @{ tekst=$tekst; temp=$d.air_temperature; vind=$d.wind_speed; retning=$ret; fukt=$d.relative_humidity; sky=$d.cloud_area_fraction }
    } catch {}
    try {
        $p = Invoke-RestMethod -Uri "https://www.yr.no/api/v0/locations/$LocationId/pollen" `
            -Headers @{"User-Agent"="PS/1.0";"Accept"="application/json"} -TimeoutSec 10
        $result.pollen = $p._embedded.pollenForecast
    } catch {}
    return $result
}

function Get-StasjonData {
    try { $r = Invoke-RestMethod -Uri $stationUrl -Method Get; return $r.observations[0] }
    catch { return $null }
}

function Get-WindDir($deg) {
    $dirs = @("N","NNO","NO","ONO","O","OSO","SO","SSO","S","SSV","SV","VSV","V","VNV","NV","NNV")
    $dirs[[math]::Round($deg / 22.5) % 16]
}

[xml]$xaml = '<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    Title="Nesodden Dashboard - Vær, Pollen og Værstasjon"
    Width="860" Height="640" MinWidth="700" MinHeight="500"
    WindowStartupLocation="CenterScreen" Background="#0d1117">
  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="*"/>
      <ColumnDefinition Width="2"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>

    <!-- VENSTRE: Vaer og Pollen -->
    <ScrollViewer Grid.Row="0" Grid.Column="0" VerticalScrollBarVisibility="Auto" Padding="0,0,4,0">
      <StackPanel Margin="14,14,10,14">
        <Border Background="#0f3460" CornerRadius="8" Padding="12" Margin="0,0,0,8">
          <StackPanel>
            <TextBlock Name="txtVaerHeader" Text="Vær og Pollen" FontSize="14" FontWeight="Bold"
                       Foreground="#00d4ff" FontFamily="Segoe UI"/>
            <TextBlock Name="txtTid" Text="Laster..." FontSize="10" Foreground="#7a9abf" FontFamily="Segoe UI"/>
          </StackPanel>
        </Border>
        <Border Background="#0a2a4a" CornerRadius="8" Padding="12" Margin="0,0,0,8">
          <StackPanel>
            <TextBlock Name="txtVaerSeksjon" Text="VÆR" FontSize="10" FontWeight="Bold" Foreground="#00d4ff"
                       Margin="0,0,0,8" FontFamily="Segoe UI"/>
            <TextBlock Name="txtVaertype" Text="..." FontSize="20" FontWeight="Bold"
                       Foreground="White" FontFamily="Segoe UI"/>
            <Grid Margin="0,10,0,0">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <StackPanel Grid.Column="0">
                <TextBlock Text="Temperatur" Foreground="#5a7a9a" FontSize="10" FontFamily="Segoe UI"/>
                <TextBlock Name="txtTemp" Text="--" FontSize="32" FontWeight="Bold"
                           Foreground="#ffcc00" FontFamily="Segoe UI"/>
                <TextBlock Text="Vind" Foreground="#5a7a9a" FontSize="10" Margin="0,8,0,0" FontFamily="Segoe UI"/>
                <TextBlock Name="txtVind" Text="--" FontSize="14" Foreground="#60a3d9" FontFamily="Segoe UI"/>
              </StackPanel>
              <StackPanel Grid.Column="1">
                <TextBlock Text="Luftfuktighet" Foreground="#5a7a9a" FontSize="10" FontFamily="Segoe UI"/>
                <TextBlock Name="txtFukt" Text="--" FontSize="32" FontWeight="Bold"
                           Foreground="#00d4ff" FontFamily="Segoe UI"/>
                <TextBlock Text="Skydekke" Foreground="#5a7a9a" FontSize="10" Margin="0,8,0,0" FontFamily="Segoe UI"/>
                <TextBlock Name="txtSky" Text="--" FontSize="14" Foreground="#aaa" FontFamily="Segoe UI"/>
              </StackPanel>
            </Grid>
          </StackPanel>
        </Border>
        <Border Background="#0a2a0a" CornerRadius="8" Padding="12" Margin="0,0,0,8">
          <StackPanel>
            <TextBlock Text="POLLENVARSEL  -  ØSTLANDET" FontSize="10" FontWeight="Bold"
                       Foreground="#66ff66" Margin="0,0,0,6" FontFamily="Segoe UI"/>
            <StackPanel Name="pollenPanel"/>
          </StackPanel>
        </Border>
      </StackPanel>
    </ScrollViewer>

    <!-- Skillelinje -->
    <Rectangle Grid.Row="0" Grid.Column="1" Fill="#1a3a6a"/>

    <!-- HOYRE: INESODDE13 Vaerstasjon -->
    <ScrollViewer Grid.Row="0" Grid.Column="2" VerticalScrollBarVisibility="Auto" Padding="0,0,4,0">
      <StackPanel Margin="10,14,14,14">
        <Border Background="#0f3460" CornerRadius="8" Padding="12" Margin="0,0,0,8">
          <StackPanel>
            <TextBlock Text="INESODDE13  -  Sproveien 225, Nesodden" FontSize="14" FontWeight="Bold"
                       Foreground="#00d4ff" FontFamily="Segoe UI"/>
            <TextBlock Name="txtStasjontid" Text="Laster..." FontSize="10" Foreground="#7a9abf" FontFamily="Segoe UI"/>
          </StackPanel>
        </Border>
        <Border Background="#0a2a4a" CornerRadius="8" Padding="14" Margin="0,0,0,8">
          <StackPanel>
            <TextBlock Name="txtStasjonTemp" Text="--" FontSize="48" FontWeight="Bold"
                       Foreground="White" FontFamily="Segoe UI"/>
            <TextBlock Name="txtStasjonFeels" Text="" FontSize="10" Foreground="#7a9abf" FontFamily="Segoe UI"/>
          </StackPanel>
        </Border>
        <UniformGrid Columns="2" Name="kortGrid"/>
        <TextBlock Name="txtStasjonStatus" Text="" FontSize="10" Foreground="#7a9abf"
                   FontFamily="Segoe UI" Margin="0,8,0,0"/>
      </StackPanel>
    </ScrollViewer>

    <!-- Fast bunnrad med Oppdater-knapp -->
    <Border Grid.Row="1" Grid.Column="0" Grid.ColumnSpan="3"
            Background="#0a0f1e" Padding="12,8">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <TextBlock Name="txtStatusBar" Text="Klar" Grid.Column="0"
                   FontSize="10" Foreground="#7a9abf" FontFamily="Segoe UI"
                   VerticalAlignment="Center"/>
        <Button Name="btnOpp" Content="  Oppdater  " Grid.Column="1"
                Height="30" Background="#00d4ff" Foreground="#111"
                FontWeight="Bold" BorderThickness="0" FontFamily="Segoe UI"
                Cursor="Hand" Padding="12,0"/>
      </Grid>
    </Border>
  </Grid>
</Window>'

$reader = [System.Xml.XmlNodeReader]::new($xaml)
$win = [System.Windows.Markup.XamlReader]::Load($reader)

$txtVaerHeader   = $win.FindName("txtVaerHeader")
$txtVaerSeksjon  = $win.FindName("txtVaerSeksjon")
$txtTid          = $win.FindName("txtTid")
$txtVaertype     = $win.FindName("txtVaertype")
$txtTemp         = $win.FindName("txtTemp")
$txtVind         = $win.FindName("txtVind")
$txtFukt         = $win.FindName("txtFukt")
$txtSky          = $win.FindName("txtSky")
$pollenPanel     = $win.FindName("pollenPanel")
$btnOpp          = $win.FindName("btnOpp")
$txtStasjontid   = $win.FindName("txtStasjontid")
$txtStasjonTemp  = $win.FindName("txtStasjonTemp")
$txtStasjonFeels = $win.FindName("txtStasjonFeels")
$kortGrid        = $win.FindName("kortGrid")
$txtStasjonStatus= $win.FindName("txtStasjonStatus")
$txtStatusBar    = $win.FindName("txtStatusBar")

# Lag kort i hoyre kolonne
$kort = @{}
$kortDef = @(
    @{key="humt";  tittel="Luftfuktighet"},
    @{key="dewp";  tittel="Duggpunkt"},
    @{key="pres";  tittel="Lufttrykk"},
    @{key="wind";  tittel="Vind"},
    @{key="gust";  tittel="Vindkast"},
    @{key="prec";  tittel="Nedbør i dag"},
    @{key="uv";    tittel="UV-indeks"},
    @{key="solar"; tittel="Solstråling"}
)
$idx = 0
foreach ($k in $kortDef) {
    $border = New-Object System.Windows.Controls.Border
    $border.Background = [System.Windows.Media.SolidColorBrush][System.Windows.Media.Color]::FromRgb(25, 40, 80)
    $border.CornerRadius = [System.Windows.CornerRadius]6
    $border.Padding = [System.Windows.Thickness]::new(10)
    if ($idx % 2 -eq 0) {
        $border.Margin = [System.Windows.Thickness]::new(0, 0, 3, 6)
    } else {
        $border.Margin = [System.Windows.Thickness]::new(3, 0, 0, 6)
    }
    $sp = New-Object System.Windows.Controls.StackPanel
    $lt = New-Object System.Windows.Controls.TextBlock
    $lt.Text = $k.tittel; $lt.FontSize = 9; $lt.FontFamily = "Segoe UI"
    $lt.Foreground = [System.Windows.Media.SolidColorBrush][System.Windows.Media.Color]::FromRgb(122, 154, 191)
    $lv = New-Object System.Windows.Controls.TextBlock
    $lv.FontSize = 15; $lv.FontWeight = "Bold"; $lv.FontFamily = "Segoe UI"
    $lv.Foreground = [System.Windows.Media.Brushes]::White
    [void]$sp.Children.Add($lt)
    [void]$sp.Children.Add($lv)
    $border.Child = $sp
    [void]$kortGrid.Children.Add($border)
    $kort[$k.key] = $lv
    $idx++
}

function Oppdater-Vaer {
    $d = Get-VaerOgPollen
    $ts = (Get-Date).ToString("HH:mm  dd.MM.yyyy")
    $txtTid.Text = "Oppdatert: $ts"
    if ($d.vaer) {
        $v = $d.vaer
        $txtVaertype.Text = $v.tekst
        $txtTemp.Text = "$($v.temp) C"
        $txtVind.Text = "$($v.vind) m/s $($v.retning)"
        $txtFukt.Text = "$($v.fukt)%"
        $txtSky.Text  = "$($v.sky)%"
        $txtTemp.Foreground = if ($v.temp -ge 20) {
            [System.Windows.Media.Brushes]::OrangeRed
        } elseif ($v.temp -ge 15) {
            [System.Windows.Media.Brushes]::Gold
        } else {
            [System.Windows.Media.SolidColorBrush][System.Windows.Media.Color]::FromRgb(96, 212, 255)
        }
    }
    $pollenPanel.Children.Clear()
    if ($d.pollen) {
        $nFarge = @{extreme="#ff3333";severe="#ff8800";moderate="#ffcc00";low="#66ff66"}
        $nNavn  = @{extreme="Ekstremt";severe="Kraftig";moderate="Moderat";low="Lavt"}
        foreach ($dag in $d.pollen) {
            $dato = ([datetime]$dag.date).ToString("dddd dd.MM").ToUpper()
            $tb = New-Object System.Windows.Controls.TextBlock
            $tb.Text = $dato; $tb.FontSize = 11; $tb.FontWeight = "Bold"
            $tb.Foreground = "#7adcff"; $tb.Margin = "0,6,0,2"; $tb.FontFamily = "Segoe UI"
            $pollenPanel.Children.Add($tb)
            foreach ($n in @("extreme","severe","moderate","low")) {
                $dist = $dag.distributions.$n
                if ($dist -and $dist.pollenTypes -and $dist.pollenTypes.Count -gt 0) {
                    $typer = ($dist.pollenTypes | ForEach-Object { $_.name }) -join ", "
                    $g = New-Object System.Windows.Controls.Grid
                    $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = "90"
                    $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = "*"
                    $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
                    $t1 = New-Object System.Windows.Controls.TextBlock
                    $t1.Text = $nNavn[$n]; $t1.Foreground = $nFarge[$n]
                    $t1.FontSize = 12; $t1.FontWeight = "Bold"; $t1.FontFamily = "Segoe UI"
                    $t2 = New-Object System.Windows.Controls.TextBlock
                    $t2.Text = $typer; $t2.Foreground = "White"
                    $t2.FontSize = 12; $t2.FontFamily = "Segoe UI"
                    [System.Windows.Controls.Grid]::SetColumn($t1, 0)
                    [System.Windows.Controls.Grid]::SetColumn($t2, 1)
                    $g.Children.Add($t1); $g.Children.Add($t2)
                    $pollenPanel.Children.Add($g)
                }
            }
        }
    }
}

function Oppdater-Stasjon {
    $txtStasjonStatus.Text = "Henter stasjonsdata..."
    $obs = Get-StasjonData
    if ($null -eq $obs) { $txtStasjonStatus.Text = "Feil: kunne ikke hente stasjonsdata"; return }
    $m = $obs.metric
    $txtStasjonTemp.Text  = "$($m.temp) °C"
    $txtStasjonFeels.Text = "Føles som $($m.heatIndex) °C   -   Duggpunkt $($m.dewpt) °C"
    $txtStasjontid.Text   = "Oppdatert: $($obs.obsTimeLocal)   -   67 m.o.h."
    $kort["humt"].Text  = "$($obs.humidity) %"
    $kort["dewp"].Text  = "$($m.dewpt) C"
    $kort["pres"].Text  = "$($m.pressure) hPa"
    $kort["wind"].Text  = "$($m.windSpeed) m/s $(Get-WindDir $obs.winddir)"
    $kort["gust"].Text  = "$($m.windGust) m/s"
    $kort["prec"].Text  = "$($m.precipTotal) mm"
    $kort["uv"].Text    = "$($obs.uv)"
    $kort["solar"].Text = "$($obs.solarRadiation) W/m2"
    $ts = (Get-Date).ToString("HH:mm:ss")
    $txtStasjonStatus.Text = "Oppdatert $ts"
    $txtStatusBar.Text = "Sist oppdatert: $ts"
}

function Oppdater-Alt {
    Oppdater-Vaer
    Oppdater-Stasjon
}

$btnOpp.Add_Click({ Oppdater-Alt })

# Synk til neste halvtime (oppdater hver 30. min)
$now = Get-Date
$minutes = $now.Minute
if ($minutes -lt 30) {
    $neste = $now.Date.AddHours($now.Hour).AddMinutes(30)
} else {
    $neste = $now.Date.AddHours($now.Hour + 1)
}
$forsinkelse = $neste - $now

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = $forsinkelse
$timer.Add_Tick({
    Oppdater-Alt
    $timer.Interval = [TimeSpan]::FromMinutes(30)
})
$timer.Start()

# Sett lokasjonstekst dynamisk
$txtVaerHeader.Text  = "Vær og Pollen  -  $geoNavn"
$txtVaerSeksjon.Text = "VÆR FOR $($geoNavn.ToUpper())"

Oppdater-Alt
$win.ShowDialog() | Out-Null
