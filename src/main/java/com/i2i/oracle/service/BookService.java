package com.i2i.oracle.service;

import com.i2i.oracle.dto.BookDto;
import oracle.jdbc.OracleTypes;
import org.springframework.stereotype.Service;

import javax.sql.DataSource;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;

@Service
public class BookService {

    private final DataSource dataSource;

    public BookService(DataSource dataSource) {
        this.dataSource = dataSource;
    }

    public void importBooks(String rawData) throws SQLException {
        try (Connection connection = dataSource.getConnection()) {
            String xmlData;
            String jsonData;

            try (CallableStatement xmlStatement =
                         connection.prepareCall("{ ? = call BOOK_OPERATIONS.TO_XML(?) }")) {
                xmlStatement.registerOutParameter(1, Types.CLOB);
                xmlStatement.setString(2, rawData);
                xmlStatement.execute();
                xmlData = xmlStatement.getString(1);
            }

            try (CallableStatement jsonStatement =
                         connection.prepareCall("{ ? = call BOOK_OPERATIONS.TO_JSON(?) }")) {
                jsonStatement.registerOutParameter(1, Types.CLOB);
                jsonStatement.setString(2, rawData);
                jsonStatement.execute();
                jsonData = jsonStatement.getString(1);
            }

            try (CallableStatement insertStatement =
                         connection.prepareCall("{ call BOOK_OPERATIONS.INSERT_BOOKS(?, ?) }")) {
                insertStatement.setString(1, xmlData);
                insertStatement.setString(2, jsonData);
                insertStatement.execute();
            }
        }
    }

    public List<BookDto> getAllBooks() throws SQLException {
        List<BookDto> books = new ArrayList<>();

        try (Connection connection = dataSource.getConnection();
             CallableStatement statement =
                     connection.prepareCall("{ call BOOK_OPERATIONS.FETCH_BOOKS(?) }")) {

            statement.registerOutParameter(1, OracleTypes.CURSOR);
            statement.execute();

            try (ResultSet resultSet = (ResultSet) statement.getObject(1)) {
                while (resultSet.next()) {
                    books.add(new BookDto(
                            resultSet.getLong("ID"),
                            resultSet.getString("TITLE"),
                            resultSet.getString("AUTHOR_NAME"),
                            resultSet.getString("PUBLISHER_NAME")
                    ));
                }
            }
        }

        return books;
    }
}