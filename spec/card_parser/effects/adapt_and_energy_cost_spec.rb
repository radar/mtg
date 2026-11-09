# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Adapt and energy costs" do
  it "parses Adapt as a conditional counter effect" do
    call = Magic::CardParser::Effect.parse("Adapt 2.").resolve_call
    expect(call).to include('add_counter "+1/+1"', "amount: 2", "none?")
  end

  it "parses an activated ability paid with energy" do
    ability = Magic::CardParser::Rules::ActivatedAbility.parse("{T}, Pay {E}{E}: Draw a card.")
    expect(ability.costs).to eq("{T}, Pay {E}{E}")
  end

  it "parses an Adapt activated ability" do
    expect(Magic::CardParser::Rules::ActivatedAbility.parse("{1}{G}: Adapt 1.")).not_to be_nil
  end
end
