# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::PayEnergy do
  it "makes 'you may pay {E}' a Choice::PayEnergy with the amount" do
    text = "Test Thing {1}{W}\nCreature — Human\nWhenever ~ attacks, you may pay {E}{E}{E}. If you do, put a +1/+1 counter on it.\n1/1\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("Magic::Choice::PayEnergy")
    expect(source).to include("amount: 3")
  end

  it "reads 'it' as the attacking creature itself in a self-attack trigger" do
    text = "Test Slith {1}{R}\nCreature — Slith\nWhenever ~ attacks, you may pay {E}{E}. If you do, it gains first strike until end of turn.\n1/1\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("Magic::Choice::PayEnergy")
    expect(source).to include('give_keyword')
  end
end
