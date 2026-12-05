package com.wustacm.wiki;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.HttpURLConnection;
import java.net.InetSocketAddress;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicInteger;

public final class FoodReaderProxyTest {
    static final String ORIGIN = "https://appassets.androidplatform.net";
    static void check(boolean pass, String message) { if (!pass) throw new AssertionError(message); }
    public static void main(String[] args) throws Exception {
        for (String path : new String[]{"canteens", "stalls/feed?canteenId=canteen-nanyuan", "stalls/stall-1/dishes",
                "dishes/dish-1", "dishes/dish-1/comments?cursor=a%2B%2F%3D&limit=12", "comments/feed", "reputation",
                "media/6499a73f-44bc-442a-aff8-90bdeadbe62e/thumbnail"}) {
            URL target = FoodReaderProxy.target("GET", ORIGIN + "/api/food/" + path);
            check(target != null && target.toString().equals("https://wiki.wustacm.com/api/food/" + path), path);
        }
        for (String path : new String[]{"admin", "auth/wechat", "me", "../admin", "%2e%2e/admin", "canteens#fragment",
                "https://evil.test", "media/not-an-id", "canteens?x=" + "x".repeat(2048)}) {
            check(FoodReaderProxy.target("GET", ORIGIN + "/api/food/" + path) == null, "rejected: " + path);
        }
        check(FoodReaderProxy.target("POST", ORIGIN + "/api/food/canteens") == null, "read only");
        check(FoodReaderProxy.target("GET", "https://evil.test/api/food/canteens") == null, "fixed local origin");
        check(FoodReaderProxy.target("GET", "https://user@appassets.androidplatform.net/api/food/canteens") == null, "no user info");
        AtomicInteger hits = new AtomicInteger();
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            hits.incrementAndGet();
            check(exchange.getRequestHeaders().getFirst("Cookie") == null, "anonymous cookie");
            check(exchange.getRequestHeaders().getFirst("Authorization") == null, "anonymous auth");
            boolean redirect = exchange.getRequestURI().getPath().equals("/redirect");
            exchange.getResponseHeaders().set("Content-Type", "application/json; charset=utf-8");
            if (redirect) exchange.getResponseHeaders().set("Location", "/unexpected");
            byte[] body = "{\"data\":[\"南苑\"]}".getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(redirect ? 302 : 200, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        server.start();
        try {
            String local = "http://127.0.0.1:" + server.getAddress().getPort();
            FoodReaderProxy.Response response = FoodReaderProxy.open("GET", ORIGIN + "/api/food/canteens",
                    target -> (HttpURLConnection) new URL(local + "/data").openConnection());
            check(response.status == 200 && response.mime.equals("application/json"), "response status/type");
            try (var body = response.body) { check(new String(body.readAllBytes(), StandardCharsets.UTF_8).contains("南苑"), "body bytes"); }
            response = FoodReaderProxy.open("GET", ORIGIN + "/api/food/canteens",
                    target -> (HttpURLConnection) new URL(local + "/redirect").openConnection());
            check(response.status == 502 && hits.get() == 2, "redirect not followed");
            response.body.close();
            response = FoodReaderProxy.open("GET", ORIGIN + "/api/food/canteens", target -> { throw new IOException("offline"); });
            check(response.status == 502 && response.mime.equals("application/json"), "network error is JSON");
            response.body.close();
        } finally { server.stop(0); }
        System.out.println("FoodReaderProxy: routes, anonymous reads, JSON, redirects and network errors PASS");
    }
}
