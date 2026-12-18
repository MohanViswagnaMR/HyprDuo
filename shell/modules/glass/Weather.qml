pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// wttr.in (location from IP), refreshed every 30 minutes.
Singleton {
    id: root
    property string temp: "--"
    property string feels: ""
    property string cond: "Weather"
    property string place: ""
    property string humidity: ""
    property string wind: ""
    property string sunrise: ""
    property string sunset: ""

    function icon(c, night) {
        c = (c || "").toLowerCase();
        if (c.includes("thunder")) return "thunderstorm";
        if (c.includes("snow") || c.includes("sleet")) return "weather_snowy";
        if (c.includes("rain") || c.includes("drizzle") || c.includes("shower")) return "rainy";
        if (c.includes("fog") || c.includes("mist") || c.includes("haze")) return "foggy";
        if (c.includes("partly")) return night ? "partly_cloudy_night" : "partly_cloudy_day";
        if (c.includes("cloud") || c.includes("overcast")) return "cloud";
        return night ? "clear_night" : "sunny";
    }

    Process {
        id: proc
        command: ["curl", "-sf", "--max-time", "15", "https://wttr.in/?format=j1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    const c = j.current_condition[0];
                    root.temp = c.temp_C + "°C";
                    root.feels = c.FeelsLikeC + "°";
                    root.cond = c.weatherDesc[0].value.trim();
                    root.humidity = c.humidity + "%";
                    root.wind = c.windspeedKmph + " km/h";
                    root.place = j.nearest_area[0].areaName[0].value;
                    root.sunrise = j.weather[0].astronomy[0].sunrise;
                    root.sunset = j.weather[0].astronomy[0].sunset;
                } catch (e) {}
            }
        }
    }
    Timer { interval: 30 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: proc.running = true }
}
