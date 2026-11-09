# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever one or more +1/+1 counters are put on ~" do
  it "writes a CounterAddedToPermanent handler" do
    text = "Test Vampire {2}{B}\nCreature — Vampire\nWhenever one or more +1/+1 counters are put on ~, you may draw two cards. If you do, you lose 2 life.\n2/2\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("Events::CounterAddedToPermanent", "Counters::Plus1Plus1")
  end
end
