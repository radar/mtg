# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::SearchLibrary do
  def parse(text) = Magic::CardParser::Effect.parse(text)

  it "searches for basic lands of listed subtypes" do
    effect = parse("Search your library for a basic Plains, Island, or Swamp card, put it onto the battlefield tapped, then shuffle.")
    expect(effect.choice_args.join).to include('card.basic_land? && card.any_type?("Plains", "Island", "Swamp")')
  end

  it "searches for basic lands of two subtypes" do
    effect = parse("Search your library for a basic Island or Swamp card, put it onto the battlefield, then shuffle.")
    expect(effect.choice_args.join).to include('card.any_type?("Island", "Swamp")')
  end

  it "parses a fetchland with a life cost" do
    ability = Magic::CardParser::Rules::ActivatedAbility.parse(
      "{T}, Pay 1 life, Sacrifice ~: Search your library for a Forest or Plains card, put it onto the battlefield, then shuffle."
    )
    expect(ability.costs).to eq("{T}, Pay 1 life, Sacrifice {this}")
  end
end
