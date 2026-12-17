(ns torrent-to-magnet
  (:require [clojure.string :as str])
  (:import [java.io File]
           [java.nio.charset StandardCharsets]
           [java.nio.file Files]
           [java.security MessageDigest]
           [java.util Arrays]))

(defn invalid [message]
  (throw (ex-info message {})))

(defn parse-bencode [^bytes data]
  (let [size (alength data)
        cursor (atom 0)]
    (letfn [(current []
              (if (< @cursor size) (bit-and 255 (aget data @cursor)) -1))
            (digit? [value]
              (<= 48 value 57))
            (ascii [begin end]
              (String. data begin (- end begin) StandardCharsets/US_ASCII))
            (byte-string []
              (let [begin @cursor]
                (while (digit? (current)) (swap! cursor inc))
                (when (or (= begin @cursor) (not= 58 (current)))
                  (invalid (str "Некорректная длина строки у байта " begin)))
                (let [digits (ascii begin @cursor)]
                  (when (and (> (count digits) 1) (= \0 (first digits)))
                    (invalid "Длина строки содержит ведущий ноль"))
                  (let [length (bigint digits)
                        payload (inc @cursor)]
                    (when (> length (- size payload))
                      (invalid "Строка выходит за границы файла"))
                    (reset! cursor (+ payload (int length)))
                    {:kind :bytes :value (Arrays/copyOfRange data payload @cursor)
                     :start begin :end @cursor}))))
            (integer []
              (let [begin @cursor]
                (swap! cursor inc)
                (let [number-start @cursor]
                  (while (and (not= -1 (current)) (not= 101 (current)))
                    (swap! cursor inc))
                  (when (= -1 (current)) (invalid "Число не завершено символом e"))
                  (let [digits (ascii number-start @cursor)]
                    (when-not (re-matches #"(?:0|-?[1-9][0-9]*)" digits)
                      (invalid "Некорректное целое число bencode"))
                    (swap! cursor inc)
                    {:kind :integer :value (bigint digits) :start begin :end @cursor}))))
            (list-value [depth]
              (let [begin @cursor]
                (swap! cursor inc)
                (loop [items []]
                  (case (current)
                    -1 (invalid "Список не завершён символом e")
                    101 (do (swap! cursor inc)
                            {:kind :list :value items :start begin :end @cursor})
                    (recur (conj items (value (inc depth))))))))
            (dictionary [depth]
              (let [begin @cursor]
                (swap! cursor inc)
                (loop [entries {} previous nil]
                  (case (current)
                    -1 (invalid "Словарь не завершён символом e")
                    101 (do (swap! cursor inc)
                            {:kind :dictionary :value entries :start begin :end @cursor})
                    (do
                      (when-not (digit? (current))
                        (invalid "Ключ словаря должен быть строкой байтов"))
                      (let [key-node (byte-string)
                            key (String. ^bytes (:value key-node) StandardCharsets/ISO_8859_1)]
                        (when (and previous (not (neg? (.compareTo ^String previous key))))
                          (invalid "Ключи словаря повторяются или не упорядочены"))
                        (recur (assoc entries key (value (inc depth))) key)))))))
            (value [depth]
              (when (> depth 64) (invalid "Вложенность bencode превышает 64 уровня"))
              (let [marker (current)]
                (cond
                  (digit? marker) (byte-string)
                  (= marker 105) (integer)
                  (= marker 108) (list-value depth)
                  (= marker 100) (dictionary depth)
                  (= marker -1) (invalid "Неожиданный конец файла")
                  :else (invalid (str "Неизвестный маркер bencode у байта " @cursor)))))]
      (let [root (value 0)]
        (when-not (= @cursor size) (invalid "После корневого значения остались лишние байты"))
        root))))

(defn nonnegative-integer? [node]
  (and (= :integer (:kind node)) (not (neg? (:value node)))))

(defn nonempty-bytes? [node]
  (and (= :bytes (:kind node)) (pos? (alength ^bytes (:value node)))))

(defn validate-info [root]
  (when-not (= :dictionary (:kind root)) (invalid "Корень torrent-файла должен быть словарём"))
  (let [info (get (:value root) "info")]
    (when-not (= :dictionary (:kind info)) (invalid "Не найден словарь info"))
    (let [fields (:value info)
          piece-length (get fields "piece length")
          pieces (get fields "pieces")
          single (get fields "length")
          files (get fields "files")]
      (when (contains? fields "meta version") (invalid "Поддерживается только BitTorrent v1"))
      (when-not (nonempty-bytes? (get fields "name")) (invalid "Поле info.name должно быть непустой строкой"))
      (when-not (and (nonnegative-integer? piece-length) (pos? (:value piece-length)))
        (invalid "Поле piece length должно быть положительным целым числом"))
      (when-not (= :bytes (:kind pieces)) (invalid "Поле pieces должно быть строкой байтов"))
      (when (= (contains? fields "length") (contains? fields "files"))
        (invalid "В info нужно ровно одно поле: length или files"))
      (let [total-length
            (if (contains? fields "length")
              (do
                (when-not (nonnegative-integer? single) (invalid "Некорректное поле length"))
                (:value single))
              (do
                (when-not (and (= :list (:kind files)) (seq (:value files)))
                  (invalid "Поле files должно быть непустым списком"))
                (reduce
                 (fn [total file]
                   (when-not (= :dictionary (:kind file)) (invalid "Элемент files должен быть словарём"))
                   (let [length (get (:value file) "length")
                         path (get (:value file) "path")]
                     (when-not (nonnegative-integer? length) (invalid "Некорректная длина файла в files"))
                     (when-not (and (= :list (:kind path)) (seq (:value path))
                                    (every? nonempty-bytes? (:value path)))
                       (invalid "Некорректный путь в files"))
                     (+ total (:value length))))
                 0N (:value files))))
            part-size (:value piece-length)
            piece-count (quot (+ total-length (dec part-size)) part-size)]
        (when-not (= (* 20 piece-count) (alength ^bytes (:value pieces)))
          (invalid "Длина pieces не соответствует числу частей")))
      info)))

(defn convert [input output]
  (when (= (.getCanonicalPath (File. input)) (.getCanonicalPath (File. output)))
    (invalid "Входной и выходной файлы должны различаться"))
  (let [data (Files/readAllBytes (.toPath (File. input)))
        info (validate-info (parse-bencode data))
        raw-info (Arrays/copyOfRange data (:start info) (:end info))
        digest (.digest (MessageDigest/getInstance "SHA-1") raw-info)
        hex (apply str (map #(format "%02x" (bit-and 255 %)) digest))
        magnet (str "magnet:?xt=urn:btih:" hex)]
    (spit output (str magnet "\n") :encoding "UTF-8")
    (println (str "SHA-1 info: " hex))
    (println magnet)
    (println (str "Сохранено: " output))))

(defn -main [& args]
  (if (not= 2 (count args))
    (do (binding [*out* *err*] (println "Запуск: clojure main.clj input.torrent output.txt"))
        (System/exit 2))
    (try
      (apply convert args)
      (catch Exception error
        (binding [*out* *err*] (println (str "Ошибка: " (.getMessage error))))
        (System/exit 1)))))

(apply -main *command-line-args*)
